-- ════════════════════════════════════════════════════════════════════
--  Okuma Dedektifi — Migration 004
--  Teacher clinical notes for students.
--  These appear in the teacher's student-detail screen and OPTIONALLY
--  in the PDF report sent to the parent (include_in_report flag).
-- ════════════════════════════════════════════════════════════════════

create table public.teacher_notes (
  id                uuid        primary key default gen_random_uuid(),
  teacher_id        uuid        not null references public.profiles(id) on delete cascade,
  student_id        uuid        not null references public.profiles(id) on delete cascade,
  note_type         text        not null check (note_type in (
                      'observation',     -- gözlem
                      'progress',        -- ilerleme notu
                      'concern',         -- endişe
                      'recommendation',  -- öneri
                      'parent_message'   -- aile için mesaj
                    )),
  body              text        not null check (length(trim(body)) > 0),
  include_in_report boolean     not null default false,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now()
);

comment on column public.teacher_notes.include_in_report is 'When true, appears in the parent-facing PDF report.';
comment on column public.teacher_notes.note_type is 'observation | progress | concern | recommendation | parent_message';

create trigger teacher_notes_updated_at
  before update on public.teacher_notes
  for each row execute function public.set_updated_at();

create index teacher_notes_student_idx        on public.teacher_notes (student_id, created_at desc);
create index teacher_notes_teacher_idx        on public.teacher_notes (teacher_id, created_at desc);
create index teacher_notes_report_visible_idx on public.teacher_notes (student_id) where include_in_report = true;

-- ═══════════════════════════════════════════════════════════════════
--  ROW LEVEL SECURITY
-- ═══════════════════════════════════════════════════════════════════
alter table public.teacher_notes enable row level security;

-- Teacher sees notes they wrote.
-- Other teachers of the same student see all notes (collaboration).
-- Student sees only notes flagged include_in_report.
-- Admins see all.
create policy teacher_notes_select on public.teacher_notes
  for select to authenticated
  using (
    public.is_admin()
    or auth.uid() = teacher_id
    or public.is_teacher_of(student_id)
    or (auth.uid() = student_id and include_in_report = true)
  );

-- Only the writing teacher (or admin) can insert/update/delete.
create policy teacher_notes_insert on public.teacher_notes
  for insert to authenticated
  with check (
    public.is_admin()
    and auth.uid() = teacher_id
    and public.is_teacher_of(student_id)
  );

create policy teacher_notes_update on public.teacher_notes
  for update to authenticated
  using (auth.uid() = teacher_id)
  with check (auth.uid() = teacher_id);

create policy teacher_notes_delete on public.teacher_notes
  for delete to authenticated
  using (auth.uid() = teacher_id or public.is_admin());

revoke all on public.teacher_notes from anon;
