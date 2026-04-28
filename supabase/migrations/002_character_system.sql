-- ════════════════════════════════════════════════════════════════════
--  Okuma Dedektifi — Migration 002
--  Character system: 17 unlockable items, per-student equipped state,
--                    append-only XP ledger.
-- ════════════════════════════════════════════════════════════════════

-- ───────────────────────────────────────────────────────────────────
-- 1. CHARACTER ITEMS (catalog — 17 seeded items)
--    Each item is an SVG layer that can be equipped on the character.
--    Slots: hat | shirt | shoes | acc | bg
-- ───────────────────────────────────────────────────────────────────
create table public.character_items (
  id            text        primary key,                 -- 'hat-detective', 'shirt-bee'
  name          text        not null,                    -- Turkish display name
  description   text        not null,                    -- short flavor text
  slot          text        not null check (slot in ('hat','shirt','shoes','acc','bg')),
  rarity        text        not null check (rarity in ('common','rare','legendary')),
  unlock_xp     int         not null default 0 check (unlock_xp >= 0),
  asset_path    text        not null,                    -- bundled asset path
  is_active     boolean     not null default true,
  display_order int         not null default 0,
  created_at    timestamptz not null default now()
);

comment on column public.character_items.unlock_xp is 'Cumulative XP threshold. Item is unlocked when student.total_xp >= unlock_xp.';

create index character_items_slot_unlock_idx on public.character_items (slot, unlock_xp);

-- ───────────────────────────────────────────────────────────────────
-- 2. STUDENT CHARACTER STATE
--    One row per student. Tracks total XP and currently-equipped items.
-- ───────────────────────────────────────────────────────────────────
create table public.student_character (
  student_id    uuid        primary key references public.profiles(id) on delete cascade,
  total_xp      int         not null default 0 check (total_xp >= 0),
  level         int         not null default 1 check (level >= 1),
  current_streak int        not null default 0 check (current_streak >= 0),
  longest_streak int        not null default 0 check (longest_streak >= 0),
  last_active_date date,
  -- Equipped items (FKs to character_items.id, nullable for unequipped)
  equipped_hat   text references public.character_items(id) on delete set null,
  equipped_shirt text references public.character_items(id) on delete set null,
  equipped_shoes text references public.character_items(id) on delete set null,
  equipped_acc   text references public.character_items(id) on delete set null,
  equipped_bg    text references public.character_items(id) on delete set null,
  updated_at    timestamptz not null default now()
);

create trigger student_character_updated_at
  before update on public.student_character
  for each row execute function public.set_updated_at();

-- ───────────────────────────────────────────────────────────────────
-- 3. XP TRANSACTIONS (append-only ledger)
--    Every XP grant gets a row. Sum of amounts == student_character.total_xp.
--    Inserted ONLY by service_role (Edge Functions / RPC). Clients
--    can SELECT their own rows but never INSERT directly.
-- ───────────────────────────────────────────────────────────────────
create table public.xp_transactions (
  id          uuid        primary key default gen_random_uuid(),
  student_id  uuid        not null references public.profiles(id) on delete cascade,
  amount      int         not null check (amount > 0),
  reason      text        not null check (reason in (
    'wordCorrect','wordCorrectPronounce',
    'sessionComplete','sessionPerfect',
    'assignmentComplete','assignmentPerfect',
    'milestoneTest','milestoneTestPerfect',
    'dailyLogin','streak3Days','streak7Days','streak30Days'
  )),
  -- Optional refs to what triggered the XP grant
  session_id    uuid       references public.session_logs(id) on delete set null,
  word_id       uuid       references public.words(id)        on delete set null,
  -- assignment_id FK added in 003
  assignment_id uuid,
  created_at  timestamptz not null default now()
);

create index xp_transactions_student_created_idx on public.xp_transactions (student_id, created_at desc);

-- ═══════════════════════════════════════════════════════════════════
--  EXTEND handle_new_user TO ALSO INITIALIZE student_character
-- ═══════════════════════════════════════════════════════════════════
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
    'student',
    'trial',
    now() + interval '7 days'
  );

  insert into public.student_character (student_id, total_xp, level)
  values (new.id, 0, 1);

  return new;
end;
$$;

-- ═══════════════════════════════════════════════════════════════════
--  RPC: award_xp
--    Single safe path for granting XP. Inserts a transaction AND
--    updates the running total atomically. Callable by authenticated
--    users on their own student_id, but the function uses SECURITY
--    DEFINER so it can write to xp_transactions (clients can't directly).
-- ═══════════════════════════════════════════════════════════════════
create or replace function public.award_xp(
  p_amount      int,
  p_reason      text,
  p_session_id  uuid default null,
  p_word_id     uuid default null
)
returns table (new_total_xp int, new_level int)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_student_id uuid := auth.uid();
  v_total      int;
  v_level      int;
begin
  if v_student_id is null then
    raise exception 'unauthenticated' using errcode = '42501';
  end if;

  if p_amount <= 0 then
    raise exception 'amount must be positive' using errcode = '22023';
  end if;

  if p_amount > 500 then
    -- Sanity ceiling: no single grant should exceed 500 XP.
    -- Streak-30 = 300, milestone-perfect = 150. Anything > 500 is a bug or attack.
    raise exception 'amount too large' using errcode = '22023';
  end if;

  insert into public.xp_transactions (student_id, amount, reason, session_id, word_id)
  values (v_student_id, p_amount, p_reason, p_session_id, p_word_id);

  -- Set bypass flag so the guard trigger lets THIS update through.
  -- The flag is local to the transaction; clients cannot set it.
  perform set_config('app.bypass_xp_guard', 'true', true);

  update public.student_character
     set total_xp = total_xp + p_amount,
         -- level formula: 1 + floor(sqrt(total_xp / 50))
         -- 0 XP -> L1, 50 -> L2, 200 -> L3, 450 -> L4, 800 -> L5
         level    = greatest(1, 1 + floor(sqrt((total_xp + p_amount)::numeric / 50.0))::int)
   where student_id = v_student_id
   returning total_xp, level into v_total, v_level;

  return query select v_total, v_level;
end;
$$;

revoke all on function public.award_xp(int, text, uuid, uuid) from public, anon;
grant execute on function public.award_xp(int, text, uuid, uuid) to authenticated;

-- ═══════════════════════════════════════════════════════════════════
--  ROW LEVEL SECURITY
-- ═══════════════════════════════════════════════════════════════════

-- ── CHARACTER ITEMS (catalog — readable by all authenticated users)
alter table public.character_items enable row level security;

create policy character_items_select on public.character_items
  for select to authenticated
  using (is_active = true);

create policy character_items_admin_modify on public.character_items
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- ── STUDENT CHARACTER ──
alter table public.student_character enable row level security;

create policy student_character_select on public.student_character
  for select to authenticated
  using (
    auth.uid() = student_id
    or public.is_admin()
    or public.is_teacher_of(student_id)
  );

-- Update: own row only. Cannot write total_xp directly (use award_xp RPC).
create policy student_character_update_own on public.student_character
  for update to authenticated
  using (auth.uid() = student_id)
  with check (auth.uid() = student_id);

-- HARDENING: prevent direct XP writes from clients.
-- Bypass: award_xp() RPC sets app.bypass_xp_guard = 'true' for its txn.
create or replace function public.student_character_block_xp_write()
returns trigger
language plpgsql
as $$
begin
  if (auth.uid() is not null) and (auth.role() = 'authenticated')
     and coalesce(current_setting('app.bypass_xp_guard', true), '') <> 'true'
  then
    if new.total_xp is distinct from old.total_xp then
      raise exception 'total_xp must be modified via award_xp() RPC' using errcode = '42501';
    end if;
    if new.level is distinct from old.level then
      raise exception 'level is computed automatically' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

create trigger student_character_no_xp_write
  before update on public.student_character
  for each row execute function public.student_character_block_xp_write();

-- ── XP TRANSACTIONS (read-only for clients) ──
alter table public.xp_transactions enable row level security;

create policy xp_transactions_select on public.xp_transactions
  for select to authenticated
  using (
    auth.uid() = student_id
    or public.is_admin()
    or public.is_teacher_of(student_id)
  );

-- No INSERT/UPDATE/DELETE policy = clients cannot write directly.
-- The award_xp() RPC is the only path (uses security definer).

-- ═══════════════════════════════════════════════════════════════════
--  GRANTS
-- ═══════════════════════════════════════════════════════════════════
revoke all on public.student_character  from anon;
revoke all on public.xp_transactions    from anon;
grant select on public.character_items  to anon;  -- catalog readable for marketing
