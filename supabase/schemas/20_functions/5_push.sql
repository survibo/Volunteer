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
