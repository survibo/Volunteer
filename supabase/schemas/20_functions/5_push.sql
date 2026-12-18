-- 함수: 알림 → send-push Edge Function 호출

CREATE OR REPLACE FUNCTION "public"."invoke_send_push"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
    AS $$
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


ALTER FUNCTION "public"."invoke_send_push"() OWNER TO "postgres";
