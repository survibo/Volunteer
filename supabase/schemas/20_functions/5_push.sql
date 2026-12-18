-- 함수: 알림 → send-push Edge Function 호출

-- 한 번의 INSERT 문에서 만들어진 알림을 묶어서 보낸다(문장 단위 트리거).
-- 푸시를 켠 기기가 있는 회원의 알림만 보내고, 요청 하나에 최대 100건을 담는다.
-- 회원 전체 알림처럼 수백 건이 한꺼번에 생겨도 요청은 몇 개뿐이다.
CREATE OR REPLACE FUNCTION "public"."invoke_send_push"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
    AS $$
declare
  v_url text;
  v_secret text;
  v_batch jsonb;
begin
  select value into v_url
  from public.push_config
  where key = 'send_push_url';

  if nullif(v_url, '') is null then
    return null;
  end if;

  select value into v_secret
  from public.push_config
  where key = 'send_push_secret';

  for v_batch in
    select jsonb_agg(jsonb_build_object(
      'id', n.id,
      'user_id', n.user_id,
      'type', n.type,
      'title', n.title,
      'body', n.body,
      'data', n.data
    ))
    from (
      select i.*, (row_number() over () - 1) / 100 as chunk
      from inserted i
      where exists (
        select 1
        from public.device_tokens d
        where d.user_id = i.user_id
          and d.platform = 'web'
      )
    ) n
    group by n.chunk
  loop
    perform net.http_post(
      url := v_url,
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-push-secret', coalesce(v_secret, '')
      ),
      body := jsonb_build_object('notifications', v_batch),
      timeout_milliseconds := 15000
    );
  end loop;

  return null;
end;
$$;


ALTER FUNCTION "public"."invoke_send_push"() OWNER TO "postgres";

-- 현재 기기의 푸시 구독을 로그인한 회원 앞으로 등록한다.
-- 한 기기(endpoint)는 한 회원에게만 속한다. 같은 기기에 다른 회원의 등록이 남아 있으면 지워서,
-- 기기를 같이 쓰는 경우에 남의 알림이 오지 않게 한다.
CREATE OR REPLACE FUNCTION "public"."save_push_subscription"("p_endpoint" "text", "p_token" "jsonb") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
    AS $$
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
$$;


ALTER FUNCTION "public"."save_push_subscription"("p_endpoint" "text", "p_token" "jsonb") OWNER TO "postgres";

-- ── 관리자 수동 알림 ─────────────────────────────────────────────────────
-- 활동 하나에 대해 알림을 받을 회원을 고른다.
--   not_applied: 신청하지 않은 회원(취소한 신청은 미신청으로 본다)
--   accepted:    참가가 확정된 회원
--   all:         전체 회원
CREATE OR REPLACE FUNCTION "private"."activity_push_recipients"("p_kind" "text", "p_activity_id" "uuid", "p_audience" "text") RETURNS SETOF "uuid"
    LANGUAGE "sql" STABLE
    SET "search_path" TO 'public'
    AS $$
  select u.id
  from users u
  left join lateral (
    select a.status from volunteer_applications a
    where p_kind = 'volunteer' and a.volunteer_activity_id = p_activity_id and a.user_id = u.id
    union all
    select a.status from education_applications a
    where p_kind = 'education' and a.education_id = p_activity_id and a.user_id = u.id
  ) app on true
  where case p_audience
    when 'all' then true
    when 'accepted' then app.status = 'accepted'
    when 'not_applied' then app.status is null or app.status = 'cancelled'
    else false
  end;
$$;


ALTER FUNCTION "private"."activity_push_recipients"("p_kind" "text", "p_activity_id" "uuid", "p_audience" "text") OWNER TO "postgres";

-- 발송 화면에 필요한 정보: 대상별 인원(전체 / 푸시를 켠 사람), 마지막 발송, 남은 재발송 대기 시간(초).
CREATE OR REPLACE FUNCTION "public"."get_activity_push_status"("p_kind" "text", "p_activity_id" "uuid") RETURNS "jsonb"
    LANGUAGE "plpgsql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
    AS $$
declare
  v_audiences jsonb;
  v_last      jsonb;
  v_wait      integer := 0;
begin
  if not private.is_admin() then
    raise exception 'admin permission required' using errcode = '42501';
  end if;

  select jsonb_object_agg(s.audience, jsonb_build_object('total', s.total, 'push', s.push))
  into v_audiences
  from (
    select
      aud.audience,
      count(r.id) as total,
      count(r.id) filter (
        where exists (
          select 1 from public.device_tokens d
          where d.user_id = r.id and d.platform = 'web'
        )
      ) as push
    from unnest(array['not_applied', 'accepted', 'all']) as aud(audience)
    left join lateral private.activity_push_recipients(p_kind, p_activity_id, aud.audience) as r(id) on true
    group by aud.audience
  ) s;

  select
    jsonb_build_object(
      'sent_at', s.sent_at,
      'audience', s.audience,
      'message', s.message,
      'recipient_count', s.recipient_count,
      'sender_name', u.name
    ),
    greatest(0, ceil(extract(epoch from (s.sent_at + interval '10 minutes' - now()))))::integer
  into v_last, v_wait
  from public.activity_push_sends s
  left join public.users u on u.id = s.sent_by
  where s.kind = p_kind and s.activity_id = p_activity_id
  order by s.sent_at desc
  limit 1;

  return jsonb_build_object(
    'audiences', v_audiences,
    'last_send', v_last,
    'wait_seconds', coalesce(v_wait, 0)
  );
end;
$$;


ALTER FUNCTION "public"."get_activity_push_status"("p_kind" "text", "p_activity_id" "uuid") OWNER TO "postgres";

-- 관리자가 활동 하나에 대해 알림을 직접 보낸다. 받은 인원 수를 돌려준다.
-- 실수로 두 번 보내지 않도록, 같은 활동에는 10분 안에 다시 보낼 수 없다.
-- 활동 행을 잠근 뒤 기록을 확인하므로 동시에 두 번 눌러도 한 번만 나간다.
CREATE OR REPLACE FUNCTION "public"."send_activity_push"("p_kind" "text", "p_activity_id" "uuid", "p_audience" "text", "p_message" "text") RETURNS integer
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
    AS $$
declare
  v_title   text;
  v_message text := btrim(coalesce(p_message, ''));
  v_count   integer;
begin
  if not private.is_admin() then
    raise exception 'admin permission required' using errcode = '42501';
  end if;

  if p_audience is null or p_audience not in ('not_applied', 'accepted', 'all') then
    raise exception 'invalid audience' using errcode = '22023';
  end if;

  if char_length(v_message) = 0 or char_length(v_message) > 200 then
    raise exception 'invalid message' using errcode = '22023';
  end if;

  if p_kind = 'volunteer' then
    select title into v_title from public.volunteer_activities where id = p_activity_id for update;
  elsif p_kind = 'education' then
    select title into v_title from public.educations where id = p_activity_id for update;
  else
    raise exception 'invalid kind' using errcode = '22023';
  end if;

  if v_title is null then
    raise exception 'activity not found' using errcode = 'P0002';
  end if;

  if exists (
    select 1 from public.activity_push_sends s
    where s.kind = p_kind
      and s.activity_id = p_activity_id
      and s.sent_at > now() - interval '10 minutes'
  ) then
    raise exception 'push_cooldown';
  end if;

  insert into public.notifications (user_id, type, title, body, data)
  select r.id, 'activity_reminder', v_title, v_message,
         jsonb_build_object('activity_id', p_activity_id, 'kind', p_kind)
  from private.activity_push_recipients(p_kind, p_activity_id, p_audience) as r(id);

  get diagnostics v_count = row_count;

  if v_count = 0 then
    raise exception 'no_recipients';
  end if;

  insert into public.activity_push_sends (kind, activity_id, audience, message, recipient_count, sent_by)
  values (p_kind, p_activity_id, p_audience, v_message, v_count, auth.uid());

  return v_count;
end;
$$;


ALTER FUNCTION "public"."send_activity_push"("p_kind" "text", "p_activity_id" "uuid", "p_audience" "text", "p_message" "text") OWNER TO "postgres";
