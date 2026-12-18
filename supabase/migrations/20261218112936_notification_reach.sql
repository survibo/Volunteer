set check_function_bodies = off;

CREATE OR REPLACE FUNCTION public.save_push_subscription(p_endpoint text, p_token jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;

  if coalesce(p_endpoint, '') !~ '^https://' or p_token is null then
    raise exception 'invalid push subscription' using errcode = '22023';
  end if;

  delete from public.device_tokens
  where endpoint = p_endpoint
    and user_id <> v_user_id;

  insert into public.device_tokens (user_id, endpoint, token, platform)
  values (v_user_id, p_endpoint, p_token, 'web')
  on conflict (user_id, endpoint)
  do update set token = excluded.token, updated_at = now();
end;
$function$
;

CREATE OR REPLACE FUNCTION public.process_deadline_approaching(p_hours integer)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
declare
  v_target timestamptz;
  r record;
begin
  v_target := date_trunc('hour', now()) + make_time(0, 0, 0) + (p_hours || ' hours')::interval;

  for r in
    select va.id, va.title, 'volunteer' as kind from public.volunteer_activities va
    where va.application_deadline > now()
      and va.application_deadline <= v_target + interval '1 hour'
      and va.application_deadline > v_target - interval '1 hour'
      and not exists (
        select 1 from public.notifications n
        where n.type = 'deadline_approaching'
          and n.data->>'activity_id' = va.id::text
          and n.data->>'hours' = p_hours::text
      )
    union all
    select va.id, va.title, 'education' as kind from public.educations va
    where va.application_deadline > now()
      and va.application_deadline <= v_target + interval '1 hour'
      and va.application_deadline > v_target - interval '1 hour'
      and not exists (
        select 1 from public.notifications n
        where n.type = 'deadline_approaching'
          and n.data->>'activity_id' = va.id::text
          and n.data->>'hours' = p_hours::text
      )
  loop
    -- 정회원·관리자 중 아직 신청하지 않은 사람에게만 알린다(취소한 신청은 미신청으로 본다).
    insert into public.notifications (user_id, type, title, body, data)
    select
      u.id,
      'deadline_approaching',
      '신청 마감이 ' || p_hours || '시간 남았습니다',
      '"' || r.title || '" ' || case when r.kind = 'volunteer' then '봉사활동' else '교육' end || ' 신청이 곧 마감됩니다.',
      jsonb_build_object('activity_id', r.id, 'kind', r.kind, 'hours', p_hours)
    from public.users u
    where u.role in ('member', 'admin')
      and not exists (
        select 1 from public.volunteer_applications a
        where r.kind = 'volunteer'
          and a.volunteer_activity_id = r.id
          and a.user_id = u.id
          and a.status <> 'cancelled'
      )
      and not exists (
        select 1 from public.education_applications a
        where r.kind = 'education'
          and a.education_id = r.id
          and a.user_id = u.id
          and a.status <> 'cancelled'
      );
  end loop;
end;
$function$
;


-- 아래는 diff가 만들지 못해 직접 쓴 부분이다.

-- 함수 실행 권한: 로그인한 회원만 자기 기기를 등록할 수 있다.
revoke all on function public.save_push_subscription(text, jsonb) from public, anon;
grant execute on function public.save_push_subscription(text, jsonb) to authenticated;

-- 마감 24시간 전 알림을 매시 5분에 확인한다.
-- 지금까지는 함수만 있고 실행해 주는 예약이 없어 한 번도 나가지 않았다.
create extension if not exists pg_cron with schema pg_catalog;

select cron.schedule(
  'deadline-approaching-24h',
  '5 * * * *',
  $$select public.process_deadline_approaching(24)$$
);
