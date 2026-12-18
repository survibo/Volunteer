-- 알림 종류 추가. diff는 enum을 새로 만들어 갈아 끼우는 방식으로 생성하는데,
-- 이 타입을 인자로 쓰는 함수가 있어 위험하므로 값만 추가하도록 직접 고쳐 썼다.
alter type "public"."notification_type" add value if not exists 'activity_reminder';


  create table "public"."activity_push_sends" (
    "id" uuid not null default gen_random_uuid(),
    "kind" text not null,
    "activity_id" uuid not null,
    "audience" text not null,
    "message" text not null,
    "recipient_count" integer not null,
    "sent_by" uuid,
    "sent_at" timestamp with time zone not null default now()
      );


alter table "public"."activity_push_sends" enable row level security;


CREATE UNIQUE INDEX activity_push_sends_pkey ON public.activity_push_sends USING btree (id);

CREATE INDEX idx_activity_push_sends_activity ON public.activity_push_sends USING btree (kind, activity_id, sent_at DESC);

alter table "public"."activity_push_sends" add constraint "activity_push_sends_pkey" PRIMARY KEY using index "activity_push_sends_pkey";

alter table "public"."activity_push_sends" add constraint "activity_push_sends_audience_check" CHECK ((audience = ANY (ARRAY['not_applied'::text, 'accepted'::text, 'all'::text]))) not valid;

alter table "public"."activity_push_sends" validate constraint "activity_push_sends_audience_check";

alter table "public"."activity_push_sends" add constraint "activity_push_sends_kind_check" CHECK ((kind = ANY (ARRAY['volunteer'::text, 'education'::text]))) not valid;

alter table "public"."activity_push_sends" validate constraint "activity_push_sends_kind_check";

alter table "public"."activity_push_sends" add constraint "activity_push_sends_sent_by_fkey" FOREIGN KEY (sent_by) REFERENCES public.users(id) ON DELETE SET NULL not valid;

alter table "public"."activity_push_sends" validate constraint "activity_push_sends_sent_by_fkey";

set check_function_bodies = off;

CREATE OR REPLACE FUNCTION public.get_activity_push_status(p_kind text, p_activity_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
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
$function$
;

CREATE OR REPLACE FUNCTION public.send_activity_push(p_kind text, p_activity_id uuid, p_audience text, p_message text)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions', 'pg_temp'
AS $function$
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
$function$
;

set check_function_bodies = off;

CREATE OR REPLACE FUNCTION private.activity_push_recipients(p_kind text, p_activity_id uuid, p_audience text)
 RETURNS SETOF uuid
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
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
$function$
;

-- 함수 실행 권한은 diff가 감지하지 못하므로 직접 쓴다.
revoke all on function private.activity_push_recipients(text, uuid, text) from public;

revoke all on function public.get_activity_push_status(text, uuid) from public, anon;
grant execute on function public.get_activity_push_status(text, uuid) to authenticated;

revoke all on function public.send_activity_push(text, uuid, text, text) from public, anon;
grant execute on function public.send_activity_push(text, uuid, text, text) to authenticated;
