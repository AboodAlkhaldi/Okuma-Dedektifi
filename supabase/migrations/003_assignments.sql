-- ════════════════════════════════════════════════════════════════════
--  Okuma Dedektifi — Migration 003
--  Assignments, test templates, milestones, notifications.
-- ════════════════════════════════════════════════════════════════════

-- ───────────────────────────────────────────────────────────────────
-- 1. TEST TEMPLATES
--    Admins (specialists) build reusable test templates: a list of
--    word IDs and which modules to evaluate them with. A template
--    is then instantiated as a milestone test for one student.
-- ───────────────────────────────────────────────────────────────────
create table public.test_templates (
  id              uuid        primary key default gen_random_uuid(),
  created_by      uuid        not null references public.profiles(id) on delete cascade,
  name            text        not null,
  description     text,
  word_ids        uuid[]      not null check (
                    cardinality(word_ids) between 10 and 20
                  ),
  module_ids      text[]      not null check (cardinality(module_ids) > 0),
  is_active       boolean     not null default true,
  created_at      timestamptz not null default now()
);

comment on column public.test_templates.word_ids is '10–20 words. Recommended 15. Used to instantiate per-student milestone tests.';

create index test_templates_creator_idx on public.test_templates (created_by);

-- ───────────────────────────────────────────────────────────────────
-- 2. STUDENT MILESTONES
--    Per-student record of milestone tests taken (or due).
--    Triggered when a student crosses N mastered words (default 50).
-- ───────────────────────────────────────────────────────────────────
create table public.student_milestones (
  id              uuid        primary key default gen_random_uuid(),
  student_id      uuid        not null references public.profiles(id) on delete cascade,
  template_id     uuid        not null references public.test_templates(id) on delete restrict,
  triggered_at_words int      not null check (triggered_at_words > 0), -- # mastered words at trigger time
  status          text        not null default 'pending'
                              check (status in ('pending','in_progress','completed','skipped')),
  score_pct       numeric(5,2) check (score_pct between 0 and 100),
  completed_at    timestamptz,
  session_id      uuid        references public.session_logs(id) on delete set null,
  created_at      timestamptz not null default now()
);

create index student_milestones_student_status_idx on public.student_milestones (student_id, status);

-- ───────────────────────────────────────────────────────────────────
-- 3. ASSIGNMENTS
--    Admin assigns specific work (modules + word lists) to a student
--    with optional due date.
-- ───────────────────────────────────────────────────────────────────
create table public.assignments (
  id              uuid        primary key default gen_random_uuid(),
  teacher_id      uuid        not null references public.profiles(id) on delete cascade,
  student_id      uuid        not null references public.profiles(id) on delete cascade,
  title           text        not null,
  instructions    text,
  module_ids      text[]      not null check (cardinality(module_ids) > 0),
  word_ids        uuid[]      not null check (cardinality(word_ids) > 0),
  due_at          timestamptz,
  status          text        not null default 'assigned'
                              check (status in ('assigned','in_progress','completed','skipped','cancelled')),
  completed_at    timestamptz,
  session_id      uuid        references public.session_logs(id) on delete set null,
  created_at      timestamptz not null default now(),
  updated_at      timestamptz not null default now()
);

create trigger assignments_updated_at
  before update on public.assignments
  for each row execute function public.set_updated_at();

create index assignments_student_status_idx on public.assignments (student_id, status);
create index assignments_teacher_idx        on public.assignments (teacher_id);
create index assignments_due_idx            on public.assignments (due_at) where due_at is not null;

-- Now retro-add the FK from session_logs.assignment_id (declared in 001 without FK)
alter table public.session_logs
  add constraint session_logs_assignment_fk
  foreign key (assignment_id) references public.assignments(id) on delete set null;

-- And from xp_transactions
alter table public.xp_transactions
  add constraint xp_transactions_assignment_fk
  foreign key (assignment_id) references public.assignments(id) on delete set null;

-- ───────────────────────────────────────────────────────────────────
-- 4. NOTIFICATIONS
--    In-app notifications (separate from push notifications).
--    Push notifications are sent by the send-notification Edge Function;
--    this table stores the in-app notification feed.
-- ───────────────────────────────────────────────────────────────────
create table public.notifications (
  id              uuid        primary key default gen_random_uuid(),
  user_id         uuid        not null references public.profiles(id) on delete cascade,
  type            text        not null check (type in (
                    'assignment_new','assignment_completed','assignment_due_soon',
                    'milestone_due','milestone_completed',
                    'streak_reminder','xp_milestone',
                    'subscription_expiring','subscription_expired',
                    'teacher_note','teacher_message'
                  )),
  title           text        not null,
  body            text        not null,
  payload         jsonb,                         -- e.g. { assignment_id: ... }
  read_at         timestamptz,
  created_at      timestamptz not null default now()
);

create index notifications_user_unread_idx on public.notifications (user_id, created_at desc)
  where read_at is null;
create index notifications_user_idx on public.notifications (user_id, created_at desc);

-- ═══════════════════════════════════════════════════════════════════
--  ROW LEVEL SECURITY
-- ═══════════════════════════════════════════════════════════════════

-- ── TEST TEMPLATES (admin-owned) ──
alter table public.test_templates enable row level security;

create policy test_templates_select on public.test_templates
  for select to authenticated
  using (
    public.is_admin()                            -- any admin can see any template
    or auth.uid() = created_by
  );

create policy test_templates_admin_modify on public.test_templates
  for all to authenticated
  using (public.is_admin())
  with check (public.is_admin() and auth.uid() = created_by);

-- ── STUDENT MILESTONES ──
alter table public.student_milestones enable row level security;

create policy student_milestones_select on public.student_milestones
  for select to authenticated
  using (
    auth.uid() = student_id
    or public.is_admin()
    or public.is_teacher_of(student_id)
  );

create policy student_milestones_admin_insert on public.student_milestones
  for insert to authenticated
  with check (public.is_admin());

create policy student_milestones_student_complete on public.student_milestones
  for update to authenticated
  using (auth.uid() = student_id)
  with check (auth.uid() = student_id);

-- ── ASSIGNMENTS ──
alter table public.assignments enable row level security;

create policy assignments_select on public.assignments
  for select to authenticated
  using (
    auth.uid() = student_id
    or auth.uid() = teacher_id
    or public.is_admin()
  );

create policy assignments_admin_insert on public.assignments
  for insert to authenticated
  with check (
    public.is_admin()
    and auth.uid() = teacher_id
    and public.is_teacher_of(student_id)  -- can only assign to managed students
  );

create policy assignments_admin_update on public.assignments
  for update to authenticated
  using (public.is_admin() and auth.uid() = teacher_id)
  with check (public.is_admin() and auth.uid() = teacher_id);

-- Students can mark their own assignment complete (status only, enforced via app)
create policy assignments_student_complete on public.assignments
  for update to authenticated
  using (auth.uid() = student_id)
  with check (auth.uid() = student_id);

-- ── NOTIFICATIONS ──
alter table public.notifications enable row level security;

create policy notifications_select on public.notifications
  for select to authenticated
  using (auth.uid() = user_id);

-- Users can only mark-read their own notifications.
create policy notifications_update_own on public.notifications
  for update to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- INSERTs come from Edge Functions (service role) only.

-- ═══════════════════════════════════════════════════════════════════
--  GRANTS
-- ═══════════════════════════════════════════════════════════════════
revoke all on public.test_templates       from anon;
revoke all on public.student_milestones   from anon;
revoke all on public.assignments          from anon;
revoke all on public.notifications        from anon;
