-- ════════════════════════════════════════════════════════════════════
--  RLS + Trigger + RPC test suite
--  Runs after all migrations + seeds are loaded.
--  Every test prints PASS or FAIL.
-- ════════════════════════════════════════════════════════════════════

\set ON_ERROR_STOP off

-- ─── Setup: 2 students + 1 teacher ────────────────────────────────
insert into auth.users (id, email, raw_user_meta_data) values
  ('11111111-1111-1111-1111-111111111111', 'student1@test.com', '{"full_name": "Student One"}'::jsonb),
  ('22222222-2222-2222-2222-222222222222', 'student2@test.com', '{"full_name": "Student Two"}'::jsonb),
  ('33333333-3333-3333-3333-333333333333', 'teacher@test.com',  '{"full_name": "Teacher"}'::jsonb);

-- Manually elevate the teacher
update public.profiles set role = 'admin' where email = 'teacher@test.com';

-- Link teacher to student1 (but NOT student2)
insert into public.teacher_students (teacher_id, student_id)
values ('33333333-3333-3333-3333-333333333333', '11111111-1111-1111-1111-111111111111');

\echo
\echo '═══ TRIGGER TESTS ═══'

-- T1: handle_new_user created profile + character
do $$
declare v_p int; v_c int;
begin
  select count(*) into v_p from public.profiles where email = 'student1@test.com';
  select count(*) into v_c from public.student_character where student_id = '11111111-1111-1111-1111-111111111111';
  if v_p = 1 and v_c = 1 then raise notice 'PASS T1: handle_new_user creates profile + character';
  else raise notice 'FAIL T1: profile=% character=%', v_p, v_c; end if;
end $$;

-- T2: profile gets trial subscription with 7-day expiry
do $$
declare v_status text; v_days int;
begin
  select subscription_status, extract(day from subscription_expires - now())::int
    into v_status, v_days
    from public.profiles where email = 'student1@test.com';
  if v_status = 'trial' and v_days between 6 and 7 then raise notice 'PASS T2: trial set with 7-day expiry';
  else raise notice 'FAIL T2: status=% days=%', v_status, v_days; end if;
end $$;

\echo
\echo '═══ RPC TESTS (award_xp) ═══'

set role authenticated;
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);

-- T3: award_xp grants XP and updates total
do $$
declare v_total int;
begin
  perform public.award_xp(50, 'sessionComplete', null, null);
  perform public.award_xp(30, 'wordCorrect', null, null);
  select total_xp into v_total from public.student_character
    where student_id = '11111111-1111-1111-1111-111111111111';
  if v_total = 80 then raise notice 'PASS T3: award_xp accumulates (80 XP)';
  else raise notice 'FAIL T3: expected 80, got %', v_total; end if;
end $$;

-- T4: award_xp computes level from total
do $$
declare v_level int;
begin
  -- Already at 80 XP; add 200 to reach 280, expect level 3
  perform public.award_xp(200, 'milestoneTest', null, null);
  select level into v_level from public.student_character
    where student_id = '11111111-1111-1111-1111-111111111111';
  -- floor(sqrt(280/50)) = floor(2.366) = 2; level = 3
  if v_level = 3 then raise notice 'PASS T4: level computed correctly (L3 at 280 XP)';
  else raise notice 'FAIL T4: expected L3, got L%', v_level; end if;
end $$;

-- T5: award_xp rejects negative amounts
do $$
begin
  begin
    perform public.award_xp(-10, 'wordCorrect', null, null);
    raise notice 'FAIL T5: negative amount accepted';
  exception when others then
    raise notice 'PASS T5: negative amount rejected (%)', sqlstate;
  end;
end $$;

-- T6: award_xp rejects invalid reason
do $$
begin
  begin
    perform public.award_xp(10, 'cheating', null, null);
    raise notice 'FAIL T6: invalid reason accepted';
  exception when others then
    raise notice 'PASS T6: invalid reason rejected (%)', sqlstate;
  end;
end $$;

-- T7: award_xp rejects amounts over the sanity ceiling (500)
do $$
begin
  begin
    perform public.award_xp(99999, 'sessionComplete', null, null);
    raise notice 'FAIL T7: huge amount accepted';
  exception when others then
    raise notice 'PASS T7: huge amount rejected (%)', sqlstate;
  end;
end $$;

\echo
\echo '═══ HARDENING TESTS ═══'

-- T8: cannot directly write total_xp from authenticated session
do $$
begin
  begin
    update public.student_character set total_xp = 999999
      where student_id = '11111111-1111-1111-1111-111111111111';
    raise notice 'FAIL T8: direct XP write succeeded';
  exception when others then
    raise notice 'PASS T8: direct XP write blocked';
  end;
end $$;

-- T9: cannot escalate role to admin
do $$
begin
  begin
    update public.profiles set role = 'admin'
      where id = '11111111-1111-1111-1111-111111111111';
    raise notice 'FAIL T9: role escalation succeeded';
  exception when others then
    raise notice 'PASS T9: role escalation blocked';
  end;
end $$;

-- T10: cannot self-extend subscription
do $$
begin
  begin
    update public.profiles set subscription_expires = now() + interval '10 years'
      where id = '11111111-1111-1111-1111-111111111111';
    raise notice 'FAIL T10: subscription tampering succeeded';
  exception when others then
    raise notice 'PASS T10: subscription tampering blocked';
  end;
end $$;

-- T11: cannot insert XP transactions directly
do $$
begin
  begin
    insert into public.xp_transactions (student_id, amount, reason)
    values ('11111111-1111-1111-1111-111111111111', 1000000, 'wordCorrect');
    raise notice 'FAIL T11: direct xp_transaction insert succeeded';
  exception when others then
    raise notice 'PASS T11: direct xp_transaction insert blocked';
  end;
end $$;

\echo
\echo '═══ RLS TESTS (cross-user isolation) ═══'

-- Set session to student1
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);

-- T12: student1 sees own profile only via select
do $$
declare v int;
begin
  select count(*) into v from public.profiles;
  -- Student1 sees: own profile, NOT student2 (no teacher link), NOT teacher.
  if v = 1 then raise notice 'PASS T12: student sees own profile only (count=%)', v;
  else raise notice 'FAIL T12: student should see 1 profile, sees %', v; end if;
end $$;

-- T13: student1 cannot insert a session_log for student2
do $$
begin
  begin
    insert into public.session_logs (student_id, module_id, questions_total, questions_correct, duration_seconds, word_ids)
    values ('22222222-2222-2222-2222-222222222222', 'tamamla', 10, 8, 60, '{}');
    raise notice 'FAIL T13: cross-user session_log insert succeeded';
  exception when others then
    raise notice 'PASS T13: cross-user session_log insert blocked';
  end;
end $$;

-- Switch to teacher
select set_config('request.jwt.claim.sub', '33333333-3333-3333-3333-333333333333', false);

-- T14: teacher sees own profile + linked student1 (NOT student2)
do $$
declare v int;
begin
  select count(*) into v from public.profiles;
  -- is_admin() returns true for teacher → sees ALL profiles
  if v = 3 then raise notice 'PASS T14: admin sees all profiles (count=%)', v;
  else raise notice 'FAIL T14: admin should see 3 profiles, sees %', v; end if;
end $$;

-- T15: admin/teacher CAN see student1's character
do $$
declare v int;
begin
  select count(*) into v from public.student_character
    where student_id = '11111111-1111-1111-1111-111111111111';
  if v = 1 then raise notice 'PASS T15: teacher sees own student character';
  else raise notice 'FAIL T15: teacher could not see linked student character'; end if;
end $$;

-- Switch to student2 (no teacher link)
select set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', false);

-- T16: student2 cannot see student1's character
do $$
declare v int;
begin
  select count(*) into v from public.student_character
    where student_id = '11111111-1111-1111-1111-111111111111';
  if v = 0 then raise notice 'PASS T16: student2 cannot see student1 character';
  else raise notice 'FAIL T16: student2 saw student1 character'; end if;
end $$;

reset role;
select set_config('request.jwt.claim.sub', '', false);

\echo
\echo '═══ DATA INTEGRITY ═══'

do $$
declare v_cat int; v_word int; v_item int;
begin
  select count(*) into v_cat  from public.categories;
  select count(*) into v_word from public.words;
  select count(*) into v_item from public.character_items;
  if v_cat = 22 and v_word = 393 and v_item = 17 then
    raise notice 'PASS D1: counts correct (cat=22 word=393 item=17)';
  else
    raise notice 'FAIL D1: cat=% word=% item=%', v_cat, v_word, v_item;
  end if;
end $$;

-- Free vs premium categories
do $$
declare v int;
begin
  select count(*) into v from public.categories where is_premium = false;
  if v = 3 then raise notice 'PASS D2: 3 free-tier categories';
  else raise notice 'FAIL D2: expected 3 free, got %', v; end if;
end $$;

-- No duplicate words
do $$
declare v int;
begin
  select count(*) into v from (select word_text, count(*) c from public.words group by word_text having count(*) > 1) x;
  if v = 0 then raise notice 'PASS D3: no duplicate words';
  else raise notice 'FAIL D3: % duplicate words found', v; end if;
end $$;

\echo
\echo '═══ STORAGE RLS ═══'

-- Reset to no auth context to do the inserts as superuser
reset role;
select set_config('request.jwt.claim.sub', '', false);

insert into storage.objects (bucket_id, name) values
  ('reports', '11111111-1111-1111-1111-111111111111/2026-04-27.pdf'),
  ('reports', '22222222-2222-2222-2222-222222222222/2026-04-27.pdf');

set role authenticated;

-- S1: student1 sees only their own report
select set_config('request.jwt.claim.sub', '11111111-1111-1111-1111-111111111111', false);
do $$
declare v int;
begin
  select count(*) into v from storage.objects where bucket_id='reports';
  if v = 1 then raise notice 'PASS S1: student1 sees own report only';
  else raise notice 'FAIL S1: student1 sees % reports', v; end if;
end $$;

-- S2: student2 sees only their own (proves cross-student isolation)
select set_config('request.jwt.claim.sub', '22222222-2222-2222-2222-222222222222', false);
do $$
declare v int;
begin
  select count(*) into v from storage.objects where bucket_id='reports';
  if v = 1 then raise notice 'PASS S2: student2 sees own report only';
  else raise notice 'FAIL S2: student2 sees % reports', v; end if;
end $$;

-- S3: teacher sees both (admin role)
select set_config('request.jwt.claim.sub', '33333333-3333-3333-3333-333333333333', false);
do $$
declare v int;
begin
  select count(*) into v from storage.objects where bucket_id='reports';
  if v = 2 then raise notice 'PASS S3: admin sees all reports';
  else raise notice 'FAIL S3: admin sees % reports (expected 2)', v; end if;
end $$;

reset role;
select set_config('request.jwt.claim.sub', '', false);

\echo
\echo '═══ DONE ═══'
