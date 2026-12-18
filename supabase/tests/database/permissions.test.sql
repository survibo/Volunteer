-- 권한 테스트: 비로그인 / 회원 / 관리자가 할 수 있는 일과 없는 일을 검증한다.
-- seed.sql의 테스트 계정(…0a 관리자, …0b 회원, …0c 대기)을 사용한다.
begin;
create extension if not exists pgtap with schema extensions;
select plan(30);

create function pg_temp.login(uid text) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  set local role authenticated;
$$;

-- ── 구조 불변식 ───────────────────────────────────────────────────────────
select is(
  (select count(*) from pg_class where relnamespace = 'public'::regnamespace and relkind = 'r' and not relrowsecurity),
  0::bigint, 'public의 모든 테이블에 RLS가 켜져 있다');

select is(
  (select count(*) from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('anon', p.oid, 'execute')),
  0::bigint, '비로그인 사용자가 실행할 수 있는 public 함수가 없다');

select bag_eq(
  $$ select p.proname::text from pg_proc p where p.pronamespace = 'public'::regnamespace and has_function_privilege('authenticated', p.oid, 'execute') $$,
  array['approve_member', 'cancel_member_approval', 'cancel_own_education_application',
        'cancel_own_volunteer_application', 'cancel_registration', 'decide_education_application',
        'decide_volunteer_application', 'grant_admin', 'save_push_subscription', 'set_user_chip', 'set_user_memo',
        'update_own_profile', 'withdraw_current_user'],
  '로그인 사용자가 호출할 수 있는 함수는 허용 목록과 정확히 같다 (새 RPC를 추가하면 이 목록도 고친다)');

select bag_eq(
  $$ select table_name::text || ':' || privilege_type from information_schema.role_table_grants where table_schema = 'public' and grantee = 'anon' $$,
  array['educations:SELECT', 'volunteer_activities:SELECT', 'push_config:SELECT'],
  '비로그인 사용자의 테이블 권한은 활동 조회와 푸시 공개키 조회뿐이다');

-- ── 비로그인 ─────────────────────────────────────────────────────────────
set local role anon;
select throws_ok($$ select public.notify_all_members('new_activity', 'x') $$, '42501', null, '비로그인: 전체 알림 발송 불가');
select throws_ok($$ select public.create_notification('00000000-0000-0000-0000-00000000000b', 'new_activity', 'x') $$, '42501', null, '비로그인: 알림 생성 불가');
select throws_ok($$ select count(*) from public.users $$, '42501', null, '비로그인: 회원 정보 조회 불가');
select throws_ok($$ select count(*) from public.notifications $$, '42501', null, '비로그인: 알림 조회 불가');
select is((select count(*) from public.volunteer_activities), 1::bigint, '비로그인: 봉사활동 목록은 볼 수 있다');
select is((select count(*) from public.push_config where key <> 'vapid_public_key'), 0::bigint, '비로그인: 푸시 비밀 값은 보이지 않는다');
reset role;

-- ── 정회원 ───────────────────────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select is((select count(*) from public.users), 1::bigint, '회원: 자기 정보만 보인다');
select is((select count(*) from public.push_config where key <> 'vapid_public_key'), 0::bigint, '회원: 푸시 비밀 값은 보이지 않는다');
select throws_ok($$ select public.notify_all_members('new_activity', 'x') $$, '42501', null, '회원: 전체 알림 발송 불가');
select throws_ok($$ update public.users set role = 'admin' where id = '00000000-0000-0000-0000-00000000000b' $$, '42501', null, '회원: 자기 역할을 직접 바꿀 수 없다');
select throws_ok($$ select public.approve_member('00000000-0000-0000-0000-00000000000c', '26-0003') $$, 'admin permission required', '회원: 다른 회원을 승인할 수 없다');
select throws_ok($$ select public.grant_admin('00000000-0000-0000-0000-00000000000b', '26-0002') $$, null, null, '회원: 스스로 관리자가 될 수 없다');
select throws_ok(
  $$ insert into public.volunteer_activities (title, location, application_deadline, starts_at, ends_at, capacity)
     values ('x', 'x', now() + interval '1 day', current_date, current_date, 1) $$,
  '42501', null, '회원: 활동을 만들 수 없다');
select throws_ok(
  $$ insert into public.volunteer_applications (volunteer_activity_id, user_id)
     values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000000c') $$,
  '42501', null, '회원: 다른 사람 이름으로 신청할 수 없다');
select lives_ok(
  $$ insert into public.volunteer_applications (volunteer_activity_id, user_id)
     values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000000b') $$,
  '회원: 본인 이름으로 신청할 수 있다');
-- RLS가 막으면 오류 없이 0행만 바뀐다. 그래서 시도한 뒤 상태가 그대로인지 확인한다.
update public.volunteer_applications set status = 'accepted', decided_at = now(), decided_by = user_id
where user_id = '00000000-0000-0000-0000-00000000000b';
select is(
  (select status::text from public.volunteer_applications where user_id = '00000000-0000-0000-0000-00000000000b'),
  'pending', '회원: 자기 신청을 스스로 수락할 수 없다');
select is((select count(*) from public.application_admin_memos), 0::bigint, '회원: 관리자 메모는 보이지 않는다');
select is((select count(*) from public.withdrawn_users), 0::bigint, '회원: 탈퇴 회원 목록은 보이지 않는다');
reset role;

-- ── 대기 회원: 다른 회원의 신청을 볼 수 없다 ─────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-00000000000c');
select is((select count(*) from public.volunteer_applications), 0::bigint, '다른 회원의 신청은 보이지 않는다');
reset role;

-- ── 관리자 ───────────────────────────────────────────────────────────────
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select is((select count(*) from public.users), 3::bigint, '관리자: 모든 회원이 보인다');
select lives_ok($$ select public.approve_member('00000000-0000-0000-0000-00000000000c', '26-0003') $$, '관리자: 회원을 승인할 수 있다');
select lives_ok(
  $$ select public.decide_volunteer_application(
       (select id from public.volunteer_applications where user_id = '00000000-0000-0000-0000-00000000000b'), 'accepted') $$,
  '관리자: 신청을 수락할 수 있다');
reset role;

select is(
  (select count(*) from public.notifications
   where user_id = '00000000-0000-0000-0000-00000000000b' and type = 'application_accepted'),
  1::bigint, '수락하면 신청자에게 알림이 만들어진다 (트리거는 권한 회수 후에도 동작)');

-- ── 푸시: 알림이 여러 건 생겨도 요청은 묶어서 보낸다 ─────────────────────
-- 회원 전체 알림에서 알림 수만큼 요청이 나가 대부분 시간 초과로 실패한 적이 있다.
insert into public.push_config (key, value) values ('send_push_url', 'http://localhost:9/send-push')
on conflict (key) do update set value = excluded.value;
insert into public.device_tokens (user_id, endpoint, token, platform) values
  ('00000000-0000-0000-0000-00000000000a', 'https://push.invalid/a', '{}', 'web'),
  ('00000000-0000-0000-0000-00000000000b', 'https://push.invalid/b', '{}', 'web');
delete from net.http_request_queue;
insert into public.notifications (user_id, type, title)
select id, 'new_activity', '묶음 발송 확인' from public.users;
select is(
  (select array_agg(jsonb_array_length(convert_from(body, 'utf8')::jsonb -> 'notifications')) from net.http_request_queue),
  array[2], '푸시: 기기를 등록한 회원의 알림만 요청 하나로 묶인다');

-- ── 푸시: 한 기기는 한 회원에게만 등록된다 ──────────────────────────────
delete from public.device_tokens;
select pg_temp.login('00000000-0000-0000-0000-00000000000a');
select lives_ok(
  $$ select public.save_push_subscription('https://push.invalid/shared', '{"keys":{}}') $$,
  '회원: 자기 기기를 푸시 대상으로 등록할 수 있다');
reset role;
select pg_temp.login('00000000-0000-0000-0000-00000000000b');
select public.save_push_subscription('https://push.invalid/shared', '{"keys":{}}');
reset role;
select is(
  (select array_agg(user_id::text) from public.device_tokens where endpoint = 'https://push.invalid/shared'),
  array['00000000-0000-0000-0000-00000000000b'],
  '푸시: 같은 기기에 다른 회원이 로그인하면 이전 회원의 등록은 지워진다');

select * from finish();
rollback;
