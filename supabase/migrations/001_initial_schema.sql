-- ════════════════════════════════════════════════════════════════════
--  Okuma Dedektifi — Migration 001
--  Initial schema: profiles, content (categories + words),
--                  progress tracking, and the foundational triggers.
--
--  RLS is ON for every table. No exceptions.
--  Service-role bypasses RLS — used only by Edge Functions.
-- ════════════════════════════════════════════════════════════════════

-- ───────────────────────────────────────────────────────────────────
-- Extensions
-- gen_random_uuid() is built-in to Postgres 13+. No extension needed.
-- pgcrypto kept for any future hashing/HMAC needs in Edge Functions.
-- ───────────────────────────────────────────────────────────────────
create extension if not exists "pgcrypto"   with schema extensions;

-- ───────────────────────────────────────────────────────────────────
-- 1. PROFILES
--    One row per auth.users row. Created automatically on signup.
--    role: 'student' (default) or 'admin' (set via direct SQL only).
-- ───────────────────────────────────────────────────────────────────
create table public.profiles (
  id                     uuid        primary key references auth.users(id) on delete cascade,
  full_name              text        not null check (length(trim(full_name)) > 0),
  email                  text        not null,
  role                   text        not null default 'student'
                                     check (role in ('student','admin')),
  -- Subscription
  subscription_status    text        not null default 'trial'
                                     check (subscription_status in ('free','trial','student','expert')),
  subscription_expires   timestamptz,
  -- Profile metadata for onboarding (set in Stage 2)
  child_age              int         check (child_age between 3 and 18),
  child_avatar_emoji     text        default '🦁',
  -- Audit
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now()
);

comment on table  public.profiles is 'One row per authenticated user. Stores role + subscription state.';
comment on column public.profiles.role is 'student | admin. Admin role is set ONLY via direct SQL by the operator.';
comment on column public.profiles.subscription_status is 'free | trial | student | expert. Updated by validate-subscription Edge Function.';

create index profiles_role_idx                 on public.profiles (role);
create index profiles_subscription_status_idx  on public.profiles (subscription_status);

-- ───────────────────────────────────────────────────────────────────
-- 2. TEACHER ⇄ STUDENT relationship (admins managing students)
--    Many-to-many. An admin can manage many students; a student can
--    have multiple specialists (e.g. doctor + school therapist).
-- ───────────────────────────────────────────────────────────────────
create table public.teacher_students (
  teacher_id  uuid        not null references public.profiles(id) on delete cascade,
  student_id  uuid        not null references public.profiles(id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (teacher_id, student_id)
);

comment on table public.teacher_students is 'Many-to-many between admin profiles (teacher_id) and student profiles (student_id).';

create index teacher_students_student_idx on public.teacher_students (student_id);

-- ───────────────────────────────────────────────────────────────────
-- 3. CATEGORIES (22 of them, seeded in 005_seed)
-- ───────────────────────────────────────────────────────────────────
create table public.categories (
  id           uuid        primary key default gen_random_uuid(),
  name         text        not null unique,           -- 'Hayvanlar', 'Meyveler', etc.
  emoji        text        not null,                  -- '🐶', '🍎'
  display_order int        not null default 0,
  is_premium   boolean     not null default true,     -- false for free tier categories
  is_active    boolean     not null default true,     -- admin can hide a category
  created_at   timestamptz not null default now()
);

comment on column public.categories.is_premium is 'False = available on Free tier. True = requires Student/Expert.';

create index categories_active_order_idx on public.categories (is_active, display_order);

-- ───────────────────────────────────────────────────────────────────
-- 4. WORDS (394 unique, seeded in 005_seed)
--    Each word lives in exactly ONE category. UNIQUE on word_text.
-- ───────────────────────────────────────────────────────────────────
create table public.words (
  id            uuid        primary key default gen_random_uuid(),
  category_id   uuid        not null references public.categories(id) on delete restrict,
  word_text     text        not null unique,                  -- 'kalem'
  emoji         text        not null,                         -- '✏️'
  syllables     text[]      not null,                         -- '{ka,lem}'
  syllable_count int        not null check (syllable_count between 1 and 6),
  first_letter  text        not null,
  last_letter   text        not null,
  rhyme_group   text,                                          -- 'em' / null
  has_svg       boolean     not null default false,            -- if a real SVG ships in the bundle
  audio_url     text,                                          -- Supabase Storage URL after TTS generation
  is_active     boolean     not null default true,
  created_at    timestamptz not null default now()
);

comment on column public.words.audio_url is 'Set by generate-tts Edge Function. URL into the audio bucket.';

create index words_category_idx       on public.words (category_id);
create index words_syllable_count_idx on public.words (syllable_count);
create index words_first_letter_idx   on public.words (first_letter);
create index words_active_idx         on public.words (is_active);

-- ───────────────────────────────────────────────────────────────────
-- 5. STUDENT WORD PROGRESS
--    One row per (student × word). Tracks mastery: how many times
--    seen, how many correct, and the current SRS-style "level".
-- ───────────────────────────────────────────────────────────────────
create table public.student_word_progress (
  student_id      uuid        not null references public.profiles(id) on delete cascade,
  word_id         uuid        not null references public.words(id)    on delete cascade,
  times_seen      int         not null default 0 check (times_seen >= 0),
  times_correct   int         not null default 0 check (times_correct >= 0),
  current_level   int         not null default 0 check (current_level between 0 and 5),
  last_seen_at    timestamptz,
  mastered_at     timestamptz,
  primary key (student_id, word_id),
  check (times_correct <= times_seen)
);

comment on column public.student_word_progress.current_level is '0=new, 1-2=learning, 3-4=practiced, 5=mastered.';

create index swp_student_level_idx   on public.student_word_progress (student_id, current_level);
create index swp_mastered_idx        on public.student_word_progress (student_id, mastered_at)
                                      where mastered_at is not null;

-- ───────────────────────────────────────────────────────────────────
-- 6. SESSION LOGS
--    One row per completed session (a child's run through a module).
--    Append-only; never updated after creation.
-- ───────────────────────────────────────────────────────────────────
create table public.session_logs (
  id                uuid        primary key default gen_random_uuid(),
  student_id        uuid        not null references public.profiles(id) on delete cascade,
  module_id         text        not null,                  -- 'tamamla', 'kafiye-eslestir', etc.
  questions_total   int         not null check (questions_total > 0),
  questions_correct int         not null check (questions_correct >= 0),
  duration_seconds  int         not null check (duration_seconds >= 0),
  xp_earned         int         not null default 0 check (xp_earned >= 0),
  word_ids          uuid[]      not null,                  -- the words seen
  -- Optional: link to an assignment when the session fulfilled homework
  assignment_id     uuid,                                  -- FK added in 003
  created_at        timestamptz not null default now(),
  check (questions_correct <= questions_total)
);

create index session_logs_student_created_idx on public.session_logs (student_id, created_at desc);
create index session_logs_module_idx          on public.session_logs (module_id);

-- ═══════════════════════════════════════════════════════════════════
--  TRIGGERS
-- ═══════════════════════════════════════════════════════════════════

-- Helper: keep updated_at fresh on profiles row updates
create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- ───────────────────────────────────────────────────────────────────
-- handle_new_user: when a row is inserted into auth.users,
-- create a matching profile row.
-- (Migration 002 will EXTEND this trigger to also create a
--  student_character row.)
-- ───────────────────────────────────────────────────────────────────
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, full_name, email, role, subscription_status, subscription_expires)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', split_part(new.email, '@', 1)),
    new.email,
    'student',                    -- always student on signup; admin set via SQL later
    'trial',
    now() + interval '7 days'     -- 7-day trial starts immediately
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ═══════════════════════════════════════════════════════════════════
--  ROW LEVEL SECURITY
-- ═══════════════════════════════════════════════════════════════════

-- Helper view: is the current user an admin?
create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce(
    (select role = 'admin' from public.profiles where id = auth.uid()),
    false
  );
$$;

-- Helper: is the current user a teacher of this student?
create or replace function public.is_teacher_of(target_student_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.teacher_students ts
    where ts.teacher_id = auth.uid()
      and ts.student_id = target_student_id
  );
$$;

-- ── PROFILES ──
alter table public.profiles enable row level security;

-- Read: own profile, OR your teacher reads your profile, OR admin reads anyone
create policy profiles_select on public.profiles
  for select to authenticated
  using (
    auth.uid() = id
    or public.is_admin()
    or public.is_teacher_of(id)
  );

-- Update: own profile only (and CANNOT change role, see below)
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- HARDENING: prevent role escalation. Even if a user finds a path
-- to UPDATE their profile, they cannot change role or subscription.
-- These columns can only be modified by service-role (Edge Functions).
create or replace function public.profiles_block_role_escalation()
returns trigger
language plpgsql
as $$
begin
  if (auth.uid() is not null) and (auth.role() = 'authenticated') then
    if new.role is distinct from old.role then
      raise exception 'role cannot be modified by user' using errcode = '42501';
    end if;
    if new.subscription_status is distinct from old.subscription_status then
      raise exception 'subscription_status cannot be modified by user' using errcode = '42501';
    end if;
    if new.subscription_expires is distinct from old.subscription_expires then
      raise exception 'subscription_expires cannot be modified by user' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

create trigger profiles_no_role_escalation
  before update on public.profiles
  for each row execute function public.profiles_block_role_escalation();

-- INSERT into profiles is done by the trigger only (security definer).
-- Direct INSERTs from clients are blocked by lacking an INSERT policy.

-- ── TEACHER ⇄ STUDENT ──
alter table public.teacher_students enable row level security;

create policy teacher_students_select on public.teacher_students
  for select to authenticated
  using (
    auth.uid() = teacher_id
    or auth.uid() = student_id
    or public.is_admin()
  );

create policy teacher_students_admin_modify on public.teacher_students
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ── CATEGORIES ──
alter table public.categories enable row level security;

create policy categories_select on public.categories
  for select to authenticated
  using (is_active = true);

create policy categories_admin_modify on public.categories
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ── WORDS ──
alter table public.words enable row level security;

create policy words_select on public.words
  for select to authenticated
  using (is_active = true);

create policy words_admin_modify on public.words
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ── STUDENT WORD PROGRESS ──
alter table public.student_word_progress enable row level security;

create policy swp_select on public.student_word_progress
  for select to authenticated
  using (
    auth.uid() = student_id
    or public.is_admin()
    or public.is_teacher_of(student_id)
  );

create policy swp_insert_own on public.student_word_progress
  for insert to authenticated
  with check (auth.uid() = student_id);

create policy swp_update_own on public.student_word_progress
  for update to authenticated
  using (auth.uid() = student_id)
  with check (auth.uid() = student_id);

-- ── SESSION LOGS ──
alter table public.session_logs enable row level security;

create policy session_logs_select on public.session_logs
  for select to authenticated
  using (
    auth.uid() = student_id
    or public.is_admin()
    or public.is_teacher_of(student_id)
  );

create policy session_logs_insert_own on public.session_logs
  for insert to authenticated
  with check (auth.uid() = student_id);

-- session_logs are append-only. No UPDATE or DELETE policies.

-- ═══════════════════════════════════════════════════════════════════
--  GRANTS
-- ═══════════════════════════════════════════════════════════════════
-- The 'authenticated' role already has the basic CRUD privileges
-- via Supabase defaults; RLS policies above gate the actual access.
-- We only need to ensure 'anon' has nothing on user-data tables.
revoke all on public.profiles               from anon;
revoke all on public.teacher_students       from anon;
revoke all on public.student_word_progress  from anon;
revoke all on public.session_logs           from anon;

-- categories + words are publicly readable for marketing/landing pages
-- (still gated by is_active = true). RLS policy enforces this.
grant select on public.categories to anon;
grant select on public.words      to anon;
