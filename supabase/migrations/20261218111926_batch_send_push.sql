drop trigger if exists "trg_notifications_send_push" on "public"."notifications";

set check_function_bodies = off;

CREATE OR REPLACE FUNCTION public.invoke_send_push()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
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
$function$
;

CREATE TRIGGER trg_notifications_send_push AFTER INSERT ON public.notifications REFERENCING NEW TABLE AS inserted FOR EACH STATEMENT EXECUTE FUNCTION public.invoke_send_push();


