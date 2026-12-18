-- 로컬 개발/테스트 전용 데이터. `supabase db reset` 때만 실행되고 운영에는 절대 적용되지 않는다.
-- 계정 3개(비밀번호는 모두 "password"): admin@local.test, member@local.test, pending@local.test

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
)
select
  '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated', u.email,
  extensions.crypt('password', extensions.gen_salt('bf')), now(),
  '{"provider":"email","providers":["email"]}', '{}', now(), now(), '', '', '', ''
from (values
  ('00000000-0000-0000-0000-00000000000a'::uuid, 'admin@local.test'),
  ('00000000-0000-0000-0000-00000000000b'::uuid, 'member@local.test'),
  ('00000000-0000-0000-0000-00000000000c'::uuid, 'pending@local.test')
) as u(id, email);

insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
select gen_random_uuid(), id, id::text, jsonb_build_object('sub', id::text, 'email', email), 'email', now(), now(), now()
from auth.users
where email like '%@local.test';

insert into public.users (id, role, member_number, name, english_name, phone, email, address, workplace_or_school, birthday, approved_at)
values
  ('00000000-0000-0000-0000-00000000000a', 'admin',   '26-0001', '테스트관리자', 'Test Admin', '010-0000-0001', 'admin@local.test',   '서울', '협회', '1990-01-01', now()),
  ('00000000-0000-0000-0000-00000000000b', 'member',  '26-0002', '테스트회원',   'Test Member', '010-0000-0002', 'member@local.test',  '서울', '학교', '1995-01-01', now()),
  ('00000000-0000-0000-0000-00000000000c', 'pending', null,      '테스트대기',   'Test Pending', '010-0000-0003', 'pending@local.test', '서울', '학교', '2000-01-01', null);

insert into public.volunteer_activities (id, title, description, location, application_deadline, starts_at, ends_at, capacity, created_by)
values ('00000000-0000-0000-0000-0000000000a1', '테스트 봉사활동', '로컬 테스트용 봉사활동입니다.', '서울', now() + interval '7 days', current_date + 10, current_date + 10, 10, '00000000-0000-0000-0000-00000000000a');

insert into public.educations (id, title, description, location, application_deadline, starts_at, ends_at, capacity, created_by)
values ('00000000-0000-0000-0000-0000000000e1', '테스트 교육', '로컬 테스트용 교육입니다.', '서울', now() + interval '7 days', current_date + 10, current_date + 10, 10, '00000000-0000-0000-0000-00000000000a');
