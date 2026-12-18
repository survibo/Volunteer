-- 보안 강화
--   1. 내부 전용 함수(알림 생성, 트리거 함수)를 Data API(/rest/v1/rpc)에서 호출할 수 없게 한다.
--   2. Storage 버킷에 파일 크기/형식 제한을 건다.
--   3. send-push Edge Function 호출에 공유 비밀 헤더를 붙인다.

-- ---------------------------------------------------------------------------
-- 1. 내부 함수: 실행 권한 회수 + search_path 고정
--    트리거는 실행 권한과 무관하게 동작하고, 함수끼리의 호출은 소유자(postgres)
--    권한으로 실행되므로 앱 동작에는 영향이 없다.
-- ---------------------------------------------------------------------------

do $$
declare
  fn regprocedure;
begin
  foreach fn in array array[
    'public.create_notification(uuid, public.notification_type, text, text, jsonb)',
    'public.notify_all_members(public.notification_type, text, text, jsonb)',
    'public.notify_all_admins(public.notification_type, text, text, jsonb)',
    'public.process_deadline_approaching(integer)',
    'public.invoke_send_push()',
    'public.on_activity_created()',
    'public.on_admin_granted()',
    'public.on_application_capacity_check()',
    'public.on_application_decided()',
    'public.on_member_approved()',
    'public.on_user_registered()',
    'public.set_updated_at()'
  ]::regprocedure[]
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', fn);
    execute format('alter function %s set search_path = public, extensions, pg_temp', fn);
  end loop;
end;
$$;

-- 앞으로 public 스키마에 새로 만드는 함수는 기본적으로 API에 노출되지 않는다.
-- 클라이언트가 호출해야 하는 함수는 마이그레이션에서 명시적으로 grant 한다.
alter default privileges for role postgres
  revoke execute on functions from public;

-- ---------------------------------------------------------------------------
-- 2. Storage 버킷 제한 (앱은 webp로 압축해 올리고, 과거 아바타는 png가 섞여 있다)
-- ---------------------------------------------------------------------------

update storage.buckets
set file_size_limit = 5 * 1024 * 1024,
    allowed_mime_types = array['image/webp', 'image/png', 'image/jpeg']
where id in ('avatars', 'education', 'volunteer');

-- ---------------------------------------------------------------------------
-- 3. send-push 공유 비밀
--    값은 DB 안에서 생성되어 git에 남지 않는다. push_config는 RLS로
--    vapid_public_key 행만 공개되므로 클라이언트는 읽을 수 없다.
-- ---------------------------------------------------------------------------

insert into public.push_config (key, value)
values ('send_push_secret', encode(extensions.gen_random_bytes(32), 'hex'))
on conflict (key) do nothing;

create or replace function public.invoke_send_push()
returns trigger
language plpgsql
security definer
set search_path = public, extensions, pg_temp
as $$
declare
  v_url text;
  v_secret text;
begin
  select value into v_url
  from public.push_config
  where key = 'send_push_url';

  if nullif(v_url, '') is null then
    return new;
  end if;

  select value into v_secret
  from public.push_config
  where key = 'send_push_secret';

  perform net.http_post(
    url := v_url,
    headers := jsonb_build_object(
      'Content-Type', 'application/json',
      'x-push-secret', coalesce(v_secret, '')
    ),
    body := jsonb_build_object(
      'type', tg_op,
      'table', tg_table_name,
      'schema', tg_table_schema,
      'record', to_jsonb(new),
      'old_record', null
    ),
    timeout_milliseconds := 1000
  );

  return new;
end;
$$;

revoke execute on function public.invoke_send_push() from public, anon, authenticated;
