-- 기준선(baseline): 2026-12-18 시점의 운영 DB 스키마 그대로.
-- 이전 마이그레이션 18개는 이력 밖 변경이 섞여 재현되지 않아 이 파일로 대체했다.
-- 이 파일은 수정하지 않는다. 변경은 항상 새 마이그레이션으로 추가한다.

-- 운영 DB의 public 스키마에는 기본 권한(default privileges)이 없다.
-- 로컬에서도 같도록 Supabase 기본값을 제거한다. 그래야 아래의 명시적 GRANT만 남는다.
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated, service_role;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated, service_role;
alter default privileges for role postgres in schema public revoke all on functions from anon, authenticated, service_role;




SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;


CREATE EXTENSION IF NOT EXISTS "pg_net" WITH SCHEMA "extensions";






CREATE SCHEMA IF NOT EXISTS "private";


ALTER SCHEMA "private" OWNER TO "postgres";




ALTER SCHEMA "public" OWNER TO "postgres";


CREATE EXTENSION IF NOT EXISTS "pg_stat_statements" WITH SCHEMA "extensions";






CREATE EXTENSION IF NOT EXISTS "pgcrypto" WITH SCHEMA "extensions";






CREATE EXTENSION IF NOT EXISTS "supabase_vault" WITH SCHEMA "vault";






CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA "extensions";






CREATE TYPE "public"."application_status" AS ENUM (
    'pending',
    'accepted',
    'rejected',
    'cancelled'
);


ALTER TYPE "public"."application_status" OWNER TO "postgres";


CREATE TYPE "public"."notification_type" AS ENUM (
    'new_activity',
    'deadline_approaching',
    'application_accepted',
    'application_rejected',
    'member_approved',
    'new_member_registered',
    'new_admin_granted',
    'activity_capacity_full'
);


ALTER TYPE "public"."notification_type" OWNER TO "postgres";


CREATE TYPE "public"."user_role" AS ENUM (
    'pending',
    'member',
    'admin'
);


ALTER TYPE "public"."user_role" OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "private"."is_active_user"() RETURNS boolean
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  select exists (
    select 1
    from users
    where id = (select auth.uid())
  );
$$;


ALTER FUNCTION "private"."is_active_user"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "private"."is_admin"() RETURNS boolean
    LANGUAGE "sql" STABLE SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
  select exists (
    select 1
    from users
    where id = (select auth.uid())
      and role = 'admin'
  );
$$;


ALTER FUNCTION "private"."is_admin"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."approve_member"("target_user_id" "uuid", "new_member_number" "text") RETURNS "text"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $_$
declare
  target_profile public.users%rowtype;
begin
  if not private.is_admin() then
    raise exception 'admin permission required';
  end if;

  if new_member_number is null or new_member_number = '' then
    raise exception 'member_number is required';
  end if;

  if new_member_number !~ '^\d{2}-\d{4}$' then
    raise exception 'member_number must be in YY-NNNN format';
  end if;

  if exists (select 1 from public.users where member_number = new_member_number and id != target_user_id) then
    raise exception 'member number already in use';
  end if;

  select *
  into target_profile
  from public.users
  where id = target_user_id
    and role = 'pending'
  for update;

  if not found then
    raise exception 'target user is not an active pending user';
  end if;

  update public.users
  set role = 'member',
      member_number = new_member_number,
      approved_at = now(),
      approved_by = (select auth.uid())
  where id = target_user_id
    and role = 'pending';

  if not found then
    raise exception 'target user approval failed';
  end if;

  return new_member_number;
end;
$_$;


ALTER FUNCTION "public"."approve_member"("target_user_id" "uuid", "new_member_number" "text") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."cancel_member_approval"("target_user_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
begin
  if not private.is_admin() then
    raise exception 'admin permission required';
  end if;

  update public.users
  set role = 'pending',
      member_number = null,
      approved_at = null,
      approved_by = null
  where id = target_user_id
    and role = 'member';

  if not found then
    raise exception 'target user is not an approved member';
  end if;
end;
$$;


ALTER FUNCTION "public"."cancel_member_approval"("target_user_id" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."cancel_own_education_application"("application_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
begin
  if not private.is_active_user() then
    raise exception 'active user required';
  end if;

  update public.education_applications ea
  set status = 'cancelled',
      cancelled_at = now(),
      cancelled_by = (select auth.uid())
  from public.educations education
  where ea.id = application_id
    and ea.education_id = education.id
    and ea.user_id = (select auth.uid())
    and ea.status = 'pending'
    and education.application_deadline > now();

  if not found then
    raise exception 'education application cannot be cancelled';
  end if;
end;
$$;


ALTER FUNCTION "public"."cancel_own_education_application"("application_id" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."cancel_own_volunteer_application"("application_id" "uuid") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
begin
  if not private.is_active_user() then
    raise exception 'active user required';
  end if;

  update public.volunteer_applications va
  set status = 'cancelled',
      cancelled_at = now(),
      cancelled_by = (select auth.uid())
  from public.volunteer_activities activity
  where va.id = application_id
    and va.volunteer_activity_id = activity.id
    and va.user_id = (select auth.uid())
    and va.status = 'pending'
    and activity.application_deadline > now();

  if not found then
    raise exception 'volunteer application cannot be cancelled';
  end if;
end;
$$;


ALTER FUNCTION "public"."cancel_own_volunteer_application"("application_id" "uuid") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."cancel_registration"() RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'auth', 'public'
    AS $$
begin
  delete from auth.users where id = (select auth.uid());
end;
$$;


ALTER FUNCTION "public"."cancel_registration"() OWNER TO "postgres";

SET default_tablespace = '';

SET default_table_access_method = "heap";


CREATE TABLE IF NOT EXISTS "public"."notifications" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "type" "public"."notification_type" NOT NULL,
    "title" "text" NOT NULL,
    "body" "text",
    "data" "jsonb",
    "is_read" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "read_at" timestamp with time zone
);


ALTER TABLE "public"."notifications" OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."create_notification"("p_user_id" "uuid", "p_type" "public"."notification_type", "p_title" "text", "p_body" "text" DEFAULT NULL::"text", "p_data" "jsonb" DEFAULT NULL::"jsonb") RETURNS "public"."notifications"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
declare
  v_notification public.notifications;
begin
  insert into public.notifications (user_id, type, title, body, data)
  values (p_user_id, p_type, p_title, p_body, p_data)
  returning * into v_notification;

  return v_notification;
end;
$$;


ALTER FUNCTION "public"."create_notification"("p_user_id" "uuid", "p_type" "public"."notification_type", "p_title" "text", "p_body" "text", "p_data" "jsonb") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."decide_education_application"("application_id" "uuid", "next_status" "public"."application_status") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  v_activity_id uuid;
  v_capacity    integer;
  v_accepted    integer;
begin
  if not private.is_admin() then
    raise exception 'admin permission required';
  end if;

  if next_status not in ('accepted', 'rejected', 'cancelled') then
    raise exception 'unsupported application status';
  end if;

  if next_status = 'accepted' then
    select education_id into v_activity_id
    from public.education_applications
    where id = application_id;

    if v_activity_id is null then
      raise exception 'education application not found';
    end if;

    select capacity into v_capacity
    from public.educations
    where id = v_activity_id;

    select count(*) into v_accepted
    from public.education_applications
    where education_id = v_activity_id and status = 'accepted';

    if v_accepted >= v_capacity then
      raise exception '정원이 모두 찼습니다. (%/%)', v_accepted, v_capacity;
    end if;
  end if;

  if next_status in ('accepted', 'rejected') then
    update public.education_applications
    set status = next_status,
        decided_at = now(),
        decided_by = (select auth.uid()),
        cancelled_at = null,
        cancelled_by = null
    where id = application_id
      and status in ('pending', 'accepted', 'rejected', 'cancelled');
  else
    update public.education_applications
    set status = 'cancelled',
        cancelled_at = now(),
        cancelled_by = (select auth.uid()),
        decided_at = null,
        decided_by = null
    where id = application_id
      and status in ('pending', 'accepted', 'rejected', 'cancelled');
  end if;

  if not found then
    raise exception 'education application cannot be decided';
  end if;
end;
$$;


ALTER FUNCTION "public"."decide_education_application"("application_id" "uuid", "next_status" "public"."application_status") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."decide_volunteer_application"("application_id" "uuid", "next_status" "public"."application_status") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  v_activity_id uuid;
  v_capacity    integer;
  v_accepted    integer;
begin
  if not private.is_admin() then
    raise exception 'admin permission required';
  end if;

  if next_status not in ('accepted', 'rejected', 'cancelled') then
    raise exception 'unsupported application status';
  end if;

  if next_status = 'accepted' then
    select volunteer_activity_id into v_activity_id
    from public.volunteer_applications
    where id = application_id;

    if v_activity_id is null then
      raise exception 'volunteer application not found';
    end if;

    select capacity into v_capacity
    from public.volunteer_activities
    where id = v_activity_id;

    select count(*) into v_accepted
    from public.volunteer_applications
    where volunteer_activity_id = v_activity_id and status = 'accepted';

    if v_accepted >= v_capacity then
      raise exception '정원이 모두 찼습니다. (%/%)', v_accepted, v_capacity;
    end if;
  end if;

  if next_status in ('accepted', 'rejected') then
    update public.volunteer_applications
    set status = next_status,
        decided_at = now(),
        decided_by = (select auth.uid()),
        cancelled_at = null,
        cancelled_by = null
    where id = application_id
      and status in ('pending', 'accepted', 'rejected', 'cancelled');
  else
    update public.volunteer_applications
    set status = 'cancelled',
        cancelled_at = now(),
        cancelled_by = (select auth.uid()),
        decided_at = null,
        decided_by = null
    where id = application_id
      and status in ('pending', 'accepted', 'rejected', 'cancelled');
  end if;

  if not found then
    raise exception 'volunteer application cannot be decided';
  end if;
end;
$$;


ALTER FUNCTION "public"."decide_volunteer_application"("application_id" "uuid", "next_status" "public"."application_status") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."grant_admin"("target_user_id" "uuid", "new_member_number" "text" DEFAULT NULL::"text") RETURNS "text"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $_$
declare
  target_profile public.users%rowtype;
begin
  if not private.is_admin() then
    raise exception 'admin permission required';
  end if;

  select *
  into target_profile
  from public.users
  where id = target_user_id
    and role in ('pending', 'member')
  for update;

  if not found then
    raise exception 'target user is not an active pending or member user';
  end if;

  if target_profile.role = 'member' then
    update public.users
    set role = 'admin'
    where id = target_user_id
      and role = 'member';

    if not found then
      raise exception 'target user admin grant failed';
    end if;

    return target_profile.member_number;
  end if;

  if new_member_number is null or new_member_number = '' then
    raise exception 'member_number is required for pending users';
  end if;

  if new_member_number !~ '^\d{2}-\d{4}$' then
    raise exception 'member_number must be in YY-NNNN format';
  end if;

  if exists (select 1 from public.users where users.member_number = new_member_number and id != target_user_id) then
    raise exception 'member number already in use';
  end if;

  update public.users
  set role = 'admin',
      member_number = new_member_number,
      approved_at = now(),
      approved_by = (select auth.uid())
  where id = target_user_id
    and role = 'pending';

  if not found then
    raise exception 'target user admin grant failed';
  end if;

  return new_member_number;
end;
$_$;


ALTER FUNCTION "public"."grant_admin"("target_user_id" "uuid", "new_member_number" "text") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."invoke_send_push"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'extensions'
    AS $$
declare
  v_url text;
begin
  select value into v_url
  from public.push_config
  where key = 'send_push_url';

  if nullif(v_url, '') is null then
    return new;
  end if;

  perform net.http_post(
    url := v_url,
    headers := jsonb_build_object('Content-Type', 'application/json'),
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


CREATE OR REPLACE FUNCTION "public"."notify_all_admins"("p_type" "public"."notification_type", "p_title" "text", "p_body" "text" DEFAULT NULL::"text", "p_data" "jsonb" DEFAULT NULL::"jsonb") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
begin
  insert into public.notifications (user_id, type, title, body, data)
  select u.id, p_type, p_title, p_body, p_data
  from public.users u
  where u.role = 'admin';
end;
$$;


ALTER FUNCTION "public"."notify_all_admins"("p_type" "public"."notification_type", "p_title" "text", "p_body" "text", "p_data" "jsonb") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."notify_all_members"("p_type" "public"."notification_type", "p_title" "text", "p_body" "text" DEFAULT NULL::"text", "p_data" "jsonb" DEFAULT NULL::"jsonb") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
begin
  insert into public.notifications (user_id, type, title, body, data)
  select u.id, p_type, p_title, p_body, p_data
  from public.users u
  where u.role in ('pending', 'member');
end;
$$;


ALTER FUNCTION "public"."notify_all_members"("p_type" "public"."notification_type", "p_title" "text", "p_body" "text", "p_data" "jsonb") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."on_activity_created"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
declare
  v_kind text;
begin
  if tg_table_name = 'volunteer_activities' then
    v_kind := 'volunteer';
  elsif tg_table_name = 'educations' then
    v_kind := 'education';
  else
    return new;
  end if;

  perform public.notify_all_members(
    'new_activity',
    '새 ' || case when v_kind = 'volunteer' then '봉사활동' else '교육' end || '이 개설되었습니다',
    new.title,
    jsonb_build_object('activity_id', new.id, 'kind', v_kind)
  );

  return new;
end;
$$;


ALTER FUNCTION "public"."on_activity_created"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."on_admin_granted"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
begin
  if new.role = 'admin' and (old.role is distinct from 'admin') then
    perform public.notify_all_admins(
      'new_admin_granted',
      '새 관리자가 생겼습니다',
      old.name || '님(' || old.member_number || ')이 관리자로 부여되었습니다.',
      jsonb_build_object('user_id', new.id, 'user_name', old.name)
    );
  end if;

  return new;
end;
$$;


ALTER FUNCTION "public"."on_admin_granted"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."on_application_capacity_check"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
declare
  v_activity_id    uuid;
  v_capacity       integer;
  v_accepted_count integer;
  v_activity_title text;
  v_kind           text;
begin
  if new.status != 'accepted' or old.status = 'accepted' then
    return new;
  end if;

  if tg_table_name = 'volunteer_applications' then
    v_kind := 'volunteer';
    v_activity_id := new.volunteer_activity_id;

    select capacity, title into v_capacity, v_activity_title
    from public.volunteer_activities
    where id = v_activity_id;

    select count(*) into v_accepted_count
    from public.volunteer_applications
    where volunteer_activity_id = v_activity_id and status = 'accepted';
  elsif tg_table_name = 'education_applications' then
    v_kind := 'education';
    v_activity_id := new.education_id;

    select capacity, title into v_capacity, v_activity_title
    from public.educations
    where id = v_activity_id;

    select count(*) into v_accepted_count
    from public.education_applications
    where education_id = v_activity_id and status = 'accepted';
  else
    return new;
  end if;

  if v_accepted_count >= v_capacity then
    perform public.notify_all_admins(
      'activity_capacity_full',
      '정원이 모두 채워졌습니다',
      '"' || v_activity_title || '" ' || case when v_kind = 'volunteer' then '봉사활동' else '교육' end || '의 정원이 모두 채워졌습니다.',
      jsonb_build_object('activity_id', v_activity_id, 'kind', v_kind, 'capacity', v_capacity)
    );
  end if;

  return new;
end;
$$;


ALTER FUNCTION "public"."on_application_capacity_check"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."on_application_decided"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
declare
  v_activity_title text;
  v_kind           text;
  v_type           public.notification_type;
  v_title          text;
  v_body           text;
  v_data           jsonb;
begin
  if old.status = new.status then
    return new;
  end if;

  if tg_table_name = 'volunteer_applications' then
    select title into v_activity_title
    from public.volunteer_activities
    where id = new.volunteer_activity_id;
    v_kind := 'volunteer';
    v_data := jsonb_build_object(
      'activity_id', new.volunteer_activity_id,
      'application_id', new.id,
      'kind', v_kind
    );
  elsif tg_table_name = 'education_applications' then
    select title into v_activity_title
    from public.educations
    where id = new.education_id;
    v_kind := 'education';
    v_data := jsonb_build_object(
      'activity_id', new.education_id,
      'application_id', new.id,
      'kind', v_kind
    );
  else
    return new;
  end if;

  case new.status
    when 'accepted' then
      v_type := 'application_accepted';
      v_title := '신청이 수락되었습니다';
      v_body := '"' || v_activity_title || '" 활동의 신청이 수락되었습니다.';
    when 'rejected' then
      v_type := 'application_rejected';
      v_title := '신청이 거절되었습니다';
      v_body := '"' || v_activity_title || '" 활동의 신청이 거절되었습니다.';
    else
      return new;
  end case;

  perform public.create_notification(new.user_id, v_type, v_title, v_body, v_data);

  return new;
end;
$$;


ALTER FUNCTION "public"."on_application_decided"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."on_member_approved"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
begin
  if new.role = 'member' and (old.role is distinct from 'member') then
    perform public.create_notification(
      new.id,
      'member_approved',
      '정회원 승급이 완료되었습니다',
      '회원번호 ' || new.member_number || '로 승급되었습니다. 이제 모든 활동에 신청할 수 있습니다.',
      jsonb_build_object('member_number', new.member_number)
    );
  end if;

  return new;
end;
$$;


ALTER FUNCTION "public"."on_member_approved"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."on_user_registered"() RETURNS "trigger"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
begin
  if new.role = 'pending' then
    perform public.notify_all_admins(
      'new_member_registered',
      '새 회원이 가입했습니다',
      new.name || '님이 가입했습니다. 승인을 진행해 주세요.',
      jsonb_build_object('user_id', new.id, 'user_name', new.name)
    );
  end if;

  return new;
end;
$$;


ALTER FUNCTION "public"."on_user_registered"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."process_deadline_approaching"("p_hours" integer) RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    AS $$
declare
  v_target timestamptz;
  r record;
begin
  v_target := date_trunc('hour', now()) + make_time(0, 0, 0) + (p_hours || ' hours')::interval;

  for r in
    select id, title, 'volunteer' as kind from public.volunteer_activities
    where application_deadline > now()
      and application_deadline <= v_target + interval '1 hour'
      and application_deadline > v_target - interval '1 hour'
      and not exists (
        select 1 from public.notifications
        where type = 'deadline_approaching'
          and data->>'activity_id' = id::text
          and data->>'hours' = p_hours::text
      )
    union all
    select id, title, 'education' as kind from public.educations
    where application_deadline > now()
      and application_deadline <= v_target + interval '1 hour'
      and application_deadline > v_target - interval '1 hour'
      and not exists (
        select 1 from public.notifications
        where type = 'deadline_approaching'
          and data->>'activity_id' = id::text
          and data->>'hours' = p_hours::text
      )
  loop
    perform public.notify_all_members(
      'deadline_approaching',
      '마감이 ' || p_hours || '시간 남았습니다',
      '"' || r.title || '" ' || case when r.kind = 'volunteer' then '봉사활동' else '교육' end || '의 신청 마감이 ' || p_hours || '시간 남았습니다.',
      jsonb_build_object('activity_id', r.id, 'kind', r.kind, 'hours', p_hours)
    );

    perform public.notify_all_admins(
      'deadline_approaching',
      '마감이 ' || p_hours || '시간 남았습니다',
      '"' || r.title || '" ' || case when r.kind = 'volunteer' then '봉사활동' else '교육' end || '의 신청 마감이 ' || p_hours || '시간 남았습니다.',
      jsonb_build_object('activity_id', r.id, 'kind', r.kind, 'hours', p_hours)
    );
  end loop;
end;
$$;


ALTER FUNCTION "public"."process_deadline_approaching"("p_hours" integer) OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."set_updated_at"() RETURNS "trigger"
    LANGUAGE "plpgsql"
    AS $$
begin
  new.updated_at = now();
  return new;
end;
$$;


ALTER FUNCTION "public"."set_updated_at"() OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."set_user_chip"("target_user_id" "uuid", "color" "text", "label" "text") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  chip_json text;
begin
  if not private.is_admin() then
    raise exception 'admin permission required';
  end if;

  chip_json := case
    when color is not null and color != '' and label is not null and label != ''
    then json_build_object('color', color, 'label', label)::text
    else null
  end;

  update public.users
  set user_chip = chip_json
  where id = target_user_id;

  if not found then
    raise exception 'target user not found';
  end if;
end;
$$;


ALTER FUNCTION "public"."set_user_chip"("target_user_id" "uuid", "color" "text", "label" "text") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."set_user_memo"("target_user_id" "uuid", "memo_text" "text") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
begin
  if not private.is_admin() then
    raise exception 'admin permission required';
  end if;

  update public.users
  set memo = nullif(memo_text, '')
  where id = target_user_id;

  if not found then
    raise exception 'target user not found';
  end if;
end;
$$;


ALTER FUNCTION "public"."set_user_memo"("target_user_id" "uuid", "memo_text" "text") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."update_own_profile"("new_name" "text", "new_phone" "text", "new_email" "text", "new_address" "text", "new_workplace_or_school" "text", "new_birthday" "date", "new_english_name" "text", "new_address_detail" "text" DEFAULT ''::"text", "new_license_number" "text" DEFAULT NULL::"text", "new_volunteer_experience" "text" DEFAULT NULL::"text", "new_education_experience" "text" DEFAULT NULL::"text", "new_avatar_path" "text" DEFAULT NULL::"text") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
begin
  if not private.is_active_user() then
    raise exception 'active user required';
  end if;

  if new_english_name is null or btrim(new_english_name) = '' then
    raise exception 'english name required';
  end if;

  update public.users
  set name = new_name,
      english_name = new_english_name,
      phone = new_phone,
      email = new_email,
      address = new_address,
      address_detail = new_address_detail,
      workplace_or_school = new_workplace_or_school,
      license_number = new_license_number,
      birthday = new_birthday,
      volunteer_experience = new_volunteer_experience,
      education_experience = new_education_experience,
      avatar_path = new_avatar_path
  where id = (select auth.uid())
    and role in ('pending', 'member', 'admin');

  if not found then
    raise exception 'profile cannot be updated';
  end if;
end;
$$;


ALTER FUNCTION "public"."update_own_profile"("new_name" "text", "new_phone" "text", "new_email" "text", "new_address" "text", "new_workplace_or_school" "text", "new_birthday" "date", "new_english_name" "text", "new_address_detail" "text", "new_license_number" "text", "new_volunteer_experience" "text", "new_education_experience" "text", "new_avatar_path" "text") OWNER TO "postgres";


CREATE OR REPLACE FUNCTION "public"."withdraw_current_user"() RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public'
    AS $$
declare
  current_profile public.users%rowtype;
begin
  select *
  into current_profile
  from public.users
  where id = (select auth.uid())
    and role in ('pending', 'member')
  for update;

  if not found then
    raise exception 'active withdrawable user required';
  end if;

  insert into public.withdrawn_users (
    user_id, role, member_number, name, phone, email,
    volunteer_experience, education_experience, withdrawn_at
  )
  values (
    current_profile.id,
    current_profile.role,
    current_profile.member_number,
    current_profile.name,
    current_profile.phone,
    current_profile.email,
    current_profile.volunteer_experience,
    current_profile.education_experience,
    now()
  );

  delete from public.users
  where id = current_profile.id;
end;
$$;


ALTER FUNCTION "public"."withdraw_current_user"() OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."application_admin_memos" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "volunteer_application_id" "uuid",
    "education_application_id" "uuid",
    "memo" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "application_admin_memos_memo_not_blank_check" CHECK (("btrim"("memo") <> ''::"text")),
    CONSTRAINT "application_admin_memos_single_application_check" CHECK (("num_nonnulls"("volunteer_application_id", "education_application_id") = 1))
);


ALTER TABLE "public"."application_admin_memos" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."device_tokens" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "endpoint" "text" NOT NULL,
    "token" "jsonb" NOT NULL,
    "platform" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "device_tokens_platform_check" CHECK (("platform" = ANY (ARRAY['web'::"text", 'ios'::"text", 'android'::"text"])))
);


ALTER TABLE "public"."device_tokens" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."education_applications" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "education_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "status" "public"."application_status" DEFAULT 'pending'::"public"."application_status" NOT NULL,
    "decided_at" timestamp with time zone,
    "decided_by" "uuid",
    "cancelled_at" timestamp with time zone,
    "cancelled_by" "uuid",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "application_note" "text",
    CONSTRAINT "education_applications_cancelled_by_check" CHECK ((("status" = 'cancelled'::"public"."application_status") OR ("cancelled_by" IS NULL))),
    CONSTRAINT "education_applications_cancelled_check" CHECK ((("status" <> 'cancelled'::"public"."application_status") OR ("cancelled_at" IS NOT NULL))),
    CONSTRAINT "education_applications_decision_check" CHECK ((("status" <> ALL (ARRAY['accepted'::"public"."application_status", 'rejected'::"public"."application_status"])) OR (("decided_at" IS NOT NULL) AND ("decided_by" IS NOT NULL)))),
    CONSTRAINT "education_applications_pending_check" CHECK ((("status" <> 'pending'::"public"."application_status") OR (("decided_at" IS NULL) AND ("decided_by" IS NULL) AND ("cancelled_at" IS NULL) AND ("cancelled_by" IS NULL))))
);


ALTER TABLE "public"."education_applications" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."educations" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "title" "text" NOT NULL,
    "description" "text",
    "image_path" "text",
    "location" "text" NOT NULL,
    "application_deadline" timestamp with time zone NOT NULL,
    "starts_at" "date" NOT NULL,
    "ends_at" "date" NOT NULL,
    "capacity" integer NOT NULL,
    "chat_link" "text",
    "created_by" "uuid",
    "updated_by" "uuid",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "require_application_note" boolean DEFAULT false NOT NULL,
    "application_note_label" "text",
    "application_note_description" "text",
    "application_note_placeholder" "text",
    CONSTRAINT "educations_capacity_check" CHECK (("capacity" > 0)),
    CONSTRAINT "educations_image_path_check" CHECK ((("image_path" IS NULL) OR (("image_path" <> ''::"text") AND ("image_path" !~ '(^|/)\.\.(/|$)'::"text") AND ("image_path" !~ '^/'::"text")))),
    CONSTRAINT "educations_schedule_check" CHECK (((("application_deadline")::"date" <= "starts_at") AND ("starts_at" <= "ends_at")))
);


ALTER TABLE "public"."educations" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."push_config" (
    "key" "text" NOT NULL,
    "value" "text" NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."push_config" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."users" (
    "id" "uuid" NOT NULL,
    "role" "public"."user_role" DEFAULT 'pending'::"public"."user_role" NOT NULL,
    "member_number" "text",
    "name" "text" NOT NULL,
    "phone" "text" NOT NULL,
    "email" "text" NOT NULL,
    "address" "text" NOT NULL,
    "address_detail" "text" DEFAULT ''::"text" NOT NULL,
    "workplace_or_school" "text" NOT NULL,
    "license_number" "text",
    "volunteer_experience" "text",
    "education_experience" "text",
    "avatar_path" "text",
    "approved_at" timestamp with time zone,
    "approved_by" "uuid",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "birthday" "date" NOT NULL,
    "user_chip" "text",
    "memo" "text",
    "english_name" "text",
    CONSTRAINT "users_approval_metadata_check" CHECK (((("role" = ANY (ARRAY['member'::"public"."user_role", 'admin'::"public"."user_role"])) AND ("approved_at" IS NOT NULL)) OR (("role" = 'pending'::"public"."user_role") AND ("approved_at" IS NULL) AND ("approved_by" IS NULL)))),
    CONSTRAINT "users_english_name_not_blank_check" CHECK ((("english_name" IS NULL) OR ("btrim"("english_name") <> ''::"text"))),
    CONSTRAINT "users_member_number_format_check" CHECK ((("member_number" IS NULL) OR ("member_number" ~ '^\d{2}-\d{4}$'::"text"))),
    CONSTRAINT "users_member_number_required_for_member_check" CHECK (((("role" = ANY (ARRAY['member'::"public"."user_role", 'admin'::"public"."user_role"])) AND ("member_number" IS NOT NULL) AND ("approved_at" IS NOT NULL)) OR (("role" = 'pending'::"public"."user_role") AND ("member_number" IS NULL))))
);


ALTER TABLE "public"."users" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."volunteer_activities" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "title" "text" NOT NULL,
    "description" "text",
    "image_path" "text",
    "location" "text" NOT NULL,
    "application_deadline" timestamp with time zone NOT NULL,
    "starts_at" "date" NOT NULL,
    "ends_at" "date" NOT NULL,
    "capacity" integer NOT NULL,
    "chat_link" "text",
    "created_by" "uuid",
    "updated_by" "uuid",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "require_application_note" boolean DEFAULT false NOT NULL,
    "application_note_label" "text",
    "application_note_description" "text",
    "application_note_placeholder" "text",
    CONSTRAINT "volunteer_activities_capacity_check" CHECK (("capacity" > 0)),
    CONSTRAINT "volunteer_activities_image_path_check" CHECK ((("image_path" IS NULL) OR (("image_path" <> ''::"text") AND ("image_path" !~ '(^|/)\.\.(/|$)'::"text") AND ("image_path" !~ '^/'::"text")))),
    CONSTRAINT "volunteer_activities_schedule_check" CHECK (((("application_deadline")::"date" <= "starts_at") AND ("starts_at" <= "ends_at")))
);


ALTER TABLE "public"."volunteer_activities" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."volunteer_applications" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "volunteer_activity_id" "uuid" NOT NULL,
    "user_id" "uuid" NOT NULL,
    "status" "public"."application_status" DEFAULT 'pending'::"public"."application_status" NOT NULL,
    "decided_at" timestamp with time zone,
    "decided_by" "uuid",
    "cancelled_at" timestamp with time zone,
    "cancelled_by" "uuid",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "application_note" "text",
    CONSTRAINT "volunteer_applications_cancelled_by_check" CHECK ((("status" = 'cancelled'::"public"."application_status") OR ("cancelled_by" IS NULL))),
    CONSTRAINT "volunteer_applications_cancelled_check" CHECK ((("status" <> 'cancelled'::"public"."application_status") OR ("cancelled_at" IS NOT NULL))),
    CONSTRAINT "volunteer_applications_decision_check" CHECK ((("status" <> ALL (ARRAY['accepted'::"public"."application_status", 'rejected'::"public"."application_status"])) OR (("decided_at" IS NOT NULL) AND ("decided_by" IS NOT NULL)))),
    CONSTRAINT "volunteer_applications_pending_check" CHECK ((("status" <> 'pending'::"public"."application_status") OR (("decided_at" IS NULL) AND ("decided_by" IS NULL) AND ("cancelled_at" IS NULL) AND ("cancelled_by" IS NULL))))
);


ALTER TABLE "public"."volunteer_applications" OWNER TO "postgres";


CREATE TABLE IF NOT EXISTS "public"."withdrawn_users" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid",
    "role" "public"."user_role" NOT NULL,
    "member_number" "text",
    "name" "text" NOT NULL,
    "phone" "text" NOT NULL,
    "email" "text" NOT NULL,
    "volunteer_experience" "text",
    "education_experience" "text",
    "withdrawn_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "withdrawn_users_member_number_format_check" CHECK ((("member_number" IS NULL) OR ("member_number" ~ '^\d{2}-\d{4}$'::"text"))),
    CONSTRAINT "withdrawn_users_role_check" CHECK (("role" = ANY (ARRAY['pending'::"public"."user_role", 'member'::"public"."user_role"])))
);


ALTER TABLE "public"."withdrawn_users" OWNER TO "postgres";


ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_education_application_id_key" UNIQUE ("education_application_id");



ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_volunteer_application_id_key" UNIQUE ("volunteer_application_id");



ALTER TABLE ONLY "public"."device_tokens"
    ADD CONSTRAINT "device_tokens_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."device_tokens"
    ADD CONSTRAINT "device_tokens_user_id_endpoint_key" UNIQUE ("user_id", "endpoint");



ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_unique_user_education" UNIQUE ("education_id", "user_id");



ALTER TABLE ONLY "public"."educations"
    ADD CONSTRAINT "educations_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."notifications"
    ADD CONSTRAINT "notifications_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."push_config"
    ADD CONSTRAINT "push_config_pkey" PRIMARY KEY ("key");



ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_member_number_key" UNIQUE ("member_number");



ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."volunteer_activities"
    ADD CONSTRAINT "volunteer_activities_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_pkey" PRIMARY KEY ("id");



ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_unique_user_activity" UNIQUE ("volunteer_activity_id", "user_id");



ALTER TABLE ONLY "public"."withdrawn_users"
    ADD CONSTRAINT "withdrawn_users_pkey" PRIMARY KEY ("id");



CREATE INDEX "education_applications_cancelled_by_idx" ON "public"."education_applications" USING "btree" ("cancelled_by");



CREATE INDEX "education_applications_created_at_idx" ON "public"."education_applications" USING "btree" ("created_at" DESC);



CREATE INDEX "education_applications_decided_by_idx" ON "public"."education_applications" USING "btree" ("decided_by");



CREATE INDEX "education_applications_education_status_idx" ON "public"."education_applications" USING "btree" ("education_id", "status");



CREATE INDEX "education_applications_user_status_idx" ON "public"."education_applications" USING "btree" ("user_id", "status");



CREATE INDEX "educations_created_by_idx" ON "public"."educations" USING "btree" ("created_by");



CREATE INDEX "educations_deadline_idx" ON "public"."educations" USING "btree" ("application_deadline");



CREATE INDEX "educations_starts_at_idx" ON "public"."educations" USING "btree" ("starts_at");



CREATE INDEX "educations_updated_by_idx" ON "public"."educations" USING "btree" ("updated_by");



CREATE INDEX "idx_device_tokens_user" ON "public"."device_tokens" USING "btree" ("user_id");



CREATE INDEX "idx_notifications_deadline_dedup" ON "public"."notifications" USING "btree" ("type", (("data" ->> 'activity_id'::"text")), (("data" ->> 'hours'::"text")));



CREATE INDEX "idx_notifications_type" ON "public"."notifications" USING "btree" ("type");



CREATE INDEX "idx_notifications_unread" ON "public"."notifications" USING "btree" ("user_id") WHERE (NOT "is_read");



CREATE INDEX "idx_notifications_user" ON "public"."notifications" USING "btree" ("user_id", "created_at" DESC);



CREATE INDEX "users_approved_by_idx" ON "public"."users" USING "btree" ("approved_by");



CREATE UNIQUE INDEX "users_email_unique_idx" ON "public"."users" USING "btree" ("email");



CREATE INDEX "users_role_idx" ON "public"."users" USING "btree" ("role");



CREATE INDEX "volunteer_activities_created_by_idx" ON "public"."volunteer_activities" USING "btree" ("created_by");



CREATE INDEX "volunteer_activities_deadline_idx" ON "public"."volunteer_activities" USING "btree" ("application_deadline");



CREATE INDEX "volunteer_activities_starts_at_idx" ON "public"."volunteer_activities" USING "btree" ("starts_at");



CREATE INDEX "volunteer_activities_updated_by_idx" ON "public"."volunteer_activities" USING "btree" ("updated_by");



CREATE INDEX "volunteer_applications_activity_status_idx" ON "public"."volunteer_applications" USING "btree" ("volunteer_activity_id", "status");



CREATE INDEX "volunteer_applications_cancelled_by_idx" ON "public"."volunteer_applications" USING "btree" ("cancelled_by");



CREATE INDEX "volunteer_applications_created_at_idx" ON "public"."volunteer_applications" USING "btree" ("created_at" DESC);



CREATE INDEX "volunteer_applications_decided_by_idx" ON "public"."volunteer_applications" USING "btree" ("decided_by");



CREATE INDEX "volunteer_applications_user_status_idx" ON "public"."volunteer_applications" USING "btree" ("user_id", "status");



CREATE INDEX "withdrawn_users_email_idx" ON "public"."withdrawn_users" USING "btree" ("email");



CREATE INDEX "withdrawn_users_withdrawn_at_idx" ON "public"."withdrawn_users" USING "btree" ("withdrawn_at" DESC);



CREATE OR REPLACE TRIGGER "set_application_admin_memos_updated_at" BEFORE UPDATE ON "public"."application_admin_memos" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_device_tokens_updated_at" BEFORE UPDATE ON "public"."device_tokens" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_education_applications_updated_at" BEFORE UPDATE ON "public"."education_applications" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_educations_updated_at" BEFORE UPDATE ON "public"."educations" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_users_updated_at" BEFORE UPDATE ON "public"."users" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_volunteer_activities_updated_at" BEFORE UPDATE ON "public"."volunteer_activities" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "set_volunteer_applications_updated_at" BEFORE UPDATE ON "public"."volunteer_applications" FOR EACH ROW EXECUTE FUNCTION "public"."set_updated_at"();



CREATE OR REPLACE TRIGGER "trg_admin_granted_notify" AFTER UPDATE OF "role" ON "public"."users" FOR EACH ROW WHEN ((("new"."role" = 'admin'::"public"."user_role") AND ("old"."role" IS DISTINCT FROM 'admin'::"public"."user_role"))) EXECUTE FUNCTION "public"."on_admin_granted"();



CREATE OR REPLACE TRIGGER "trg_education_application_decided_notify" AFTER UPDATE OF "status" ON "public"."education_applications" FOR EACH ROW WHEN ((("old"."status" IS DISTINCT FROM "new"."status") AND ("new"."status" = ANY (ARRAY['accepted'::"public"."application_status", 'rejected'::"public"."application_status"])))) EXECUTE FUNCTION "public"."on_application_decided"();



CREATE OR REPLACE TRIGGER "trg_education_capacity_check" AFTER UPDATE OF "status" ON "public"."education_applications" FOR EACH ROW WHEN ((("new"."status" = 'accepted'::"public"."application_status") AND ("old"."status" IS DISTINCT FROM 'accepted'::"public"."application_status"))) EXECUTE FUNCTION "public"."on_application_capacity_check"();



CREATE OR REPLACE TRIGGER "trg_education_created_notify" AFTER INSERT ON "public"."educations" FOR EACH ROW EXECUTE FUNCTION "public"."on_activity_created"();



CREATE OR REPLACE TRIGGER "trg_member_approved_notify" AFTER UPDATE OF "role" ON "public"."users" FOR EACH ROW WHEN ((("new"."role" = 'member'::"public"."user_role") AND ("old"."role" IS DISTINCT FROM 'member'::"public"."user_role"))) EXECUTE FUNCTION "public"."on_member_approved"();



CREATE OR REPLACE TRIGGER "trg_notifications_send_push" AFTER INSERT ON "public"."notifications" FOR EACH ROW EXECUTE FUNCTION "public"."invoke_send_push"();



CREATE OR REPLACE TRIGGER "trg_user_registered_notify" AFTER INSERT ON "public"."users" FOR EACH ROW WHEN (("new"."role" = 'pending'::"public"."user_role")) EXECUTE FUNCTION "public"."on_user_registered"();



CREATE OR REPLACE TRIGGER "trg_volunteer_activity_created_notify" AFTER INSERT ON "public"."volunteer_activities" FOR EACH ROW EXECUTE FUNCTION "public"."on_activity_created"();



CREATE OR REPLACE TRIGGER "trg_volunteer_application_decided_notify" AFTER UPDATE OF "status" ON "public"."volunteer_applications" FOR EACH ROW WHEN ((("old"."status" IS DISTINCT FROM "new"."status") AND ("new"."status" = ANY (ARRAY['accepted'::"public"."application_status", 'rejected'::"public"."application_status"])))) EXECUTE FUNCTION "public"."on_application_decided"();



CREATE OR REPLACE TRIGGER "trg_volunteer_capacity_check" AFTER UPDATE OF "status" ON "public"."volunteer_applications" FOR EACH ROW WHEN ((("new"."status" = 'accepted'::"public"."application_status") AND ("old"."status" IS DISTINCT FROM 'accepted'::"public"."application_status"))) EXECUTE FUNCTION "public"."on_application_capacity_check"();



ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_education_application_id_fkey" FOREIGN KEY ("education_application_id") REFERENCES "public"."education_applications"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_volunteer_application_id_fkey" FOREIGN KEY ("volunteer_application_id") REFERENCES "public"."volunteer_applications"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."device_tokens"
    ADD CONSTRAINT "device_tokens_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_cancelled_by_fkey" FOREIGN KEY ("cancelled_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_decided_by_fkey" FOREIGN KEY ("decided_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_education_id_fkey" FOREIGN KEY ("education_id") REFERENCES "public"."educations"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."educations"
    ADD CONSTRAINT "educations_created_by_fkey" FOREIGN KEY ("created_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."educations"
    ADD CONSTRAINT "educations_updated_by_fkey" FOREIGN KEY ("updated_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."notifications"
    ADD CONSTRAINT "notifications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_approved_by_fkey" FOREIGN KEY ("approved_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_id_fkey" FOREIGN KEY ("id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."volunteer_activities"
    ADD CONSTRAINT "volunteer_activities_created_by_fkey" FOREIGN KEY ("created_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."volunteer_activities"
    ADD CONSTRAINT "volunteer_activities_updated_by_fkey" FOREIGN KEY ("updated_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_cancelled_by_fkey" FOREIGN KEY ("cancelled_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_decided_by_fkey" FOREIGN KEY ("decided_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;



ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;



ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_volunteer_activity_id_fkey" FOREIGN KEY ("volunteer_activity_id") REFERENCES "public"."volunteer_activities"("id") ON DELETE CASCADE;



CREATE POLICY "Active users can read educations" ON "public"."educations" FOR SELECT TO "authenticated" USING ("private"."is_active_user"());



CREATE POLICY "Active users can read volunteer activities" ON "public"."volunteer_activities" FOR SELECT TO "authenticated" USING ("private"."is_active_user"());



CREATE POLICY "Admins can create educations" ON "public"."educations" FOR INSERT TO "authenticated" WITH CHECK ("private"."is_admin"());



CREATE POLICY "Admins can create volunteer activities" ON "public"."volunteer_activities" FOR INSERT TO "authenticated" WITH CHECK ("private"."is_admin"());



CREATE POLICY "Admins can delete educations" ON "public"."educations" FOR DELETE TO "authenticated" USING ("private"."is_admin"());



CREATE POLICY "Admins can delete volunteer activities" ON "public"."volunteer_activities" FOR DELETE TO "authenticated" USING ("private"."is_admin"());



CREATE POLICY "Admins can manage application admin memos" ON "public"."application_admin_memos" TO "authenticated" USING ("private"."is_admin"()) WITH CHECK ("private"."is_admin"());



CREATE POLICY "Admins can read education applications" ON "public"."education_applications" FOR SELECT TO "authenticated" USING ("private"."is_admin"());



CREATE POLICY "Admins can read educations" ON "public"."educations" FOR SELECT TO "authenticated" USING ("private"."is_admin"());



CREATE POLICY "Admins can read users" ON "public"."users" FOR SELECT TO "authenticated" USING ("private"."is_admin"());



CREATE POLICY "Admins can read volunteer activities" ON "public"."volunteer_activities" FOR SELECT TO "authenticated" USING ("private"."is_admin"());



CREATE POLICY "Admins can read volunteer applications" ON "public"."volunteer_applications" FOR SELECT TO "authenticated" USING ("private"."is_admin"());



CREATE POLICY "Admins can read withdrawn users" ON "public"."withdrawn_users" FOR SELECT TO "authenticated" USING ("private"."is_admin"());



CREATE POLICY "Admins can update educations" ON "public"."educations" FOR UPDATE TO "authenticated" USING ("private"."is_admin"()) WITH CHECK ("private"."is_admin"());



CREATE POLICY "Admins can update users" ON "public"."users" FOR UPDATE TO "authenticated" USING ("private"."is_admin"()) WITH CHECK ("private"."is_admin"());



CREATE POLICY "Admins can update volunteer activities" ON "public"."volunteer_activities" FOR UPDATE TO "authenticated" USING ("private"."is_admin"()) WITH CHECK ("private"."is_admin"());



CREATE POLICY "Anyone can read educations" ON "public"."educations" FOR SELECT USING (true);



CREATE POLICY "Anyone can read volunteer_activities" ON "public"."volunteer_activities" FOR SELECT USING (true);



CREATE POLICY "Users can apply to educations" ON "public"."education_applications" FOR INSERT TO "authenticated" WITH CHECK ((("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND ("status" = 'pending'::"public"."application_status") AND "private"."is_active_user"() AND (EXISTS ( SELECT 1
   FROM "public"."educations"
  WHERE (("educations"."id" = "education_applications"."education_id") AND ("educations"."application_deadline" > "now"()))))));



CREATE POLICY "Users can apply to volunteer activities" ON "public"."volunteer_applications" FOR INSERT TO "authenticated" WITH CHECK ((("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND ("status" = 'pending'::"public"."application_status") AND "private"."is_active_user"() AND (EXISTS ( SELECT 1
   FROM "public"."volunteer_activities"
  WHERE (("volunteer_activities"."id" = "volunteer_applications"."volunteer_activity_id") AND ("volunteer_activities"."application_deadline" > "now"()))))));



CREATE POLICY "Users can create own profile" ON "public"."users" FOR INSERT TO "authenticated" WITH CHECK ((("id" = ( SELECT "auth"."uid"() AS "uid")) AND ("role" = 'pending'::"public"."user_role") AND ("member_number" IS NULL) AND ("approved_at" IS NULL) AND ("approved_by" IS NULL)));



CREATE POLICY "Users can re-apply after cancellation" ON "public"."education_applications" FOR UPDATE TO "authenticated" USING ((("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND ("status" = 'cancelled'::"public"."application_status") AND "private"."is_active_user"())) WITH CHECK ((("status" = 'pending'::"public"."application_status") AND ("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND (EXISTS ( SELECT 1
   FROM "public"."educations"
  WHERE (("educations"."id" = "education_applications"."education_id") AND ("educations"."application_deadline" > "now"()))))));



CREATE POLICY "Users can re-apply after cancellation" ON "public"."volunteer_applications" FOR UPDATE TO "authenticated" USING ((("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND ("status" = 'cancelled'::"public"."application_status") AND "private"."is_active_user"())) WITH CHECK ((("status" = 'pending'::"public"."application_status") AND ("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND (EXISTS ( SELECT 1
   FROM "public"."volunteer_activities"
  WHERE (("volunteer_activities"."id" = "volunteer_applications"."volunteer_activity_id") AND ("volunteer_activities"."application_deadline" > "now"()))))));



CREATE POLICY "Users can read own education applications" ON "public"."education_applications" FOR SELECT TO "authenticated" USING ((("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND "private"."is_active_user"()));



CREATE POLICY "Users can read own profile" ON "public"."users" FOR SELECT TO "authenticated" USING (("id" = ( SELECT "auth"."uid"() AS "uid")));



CREATE POLICY "Users can read own volunteer applications" ON "public"."volunteer_applications" FOR SELECT TO "authenticated" USING ((("user_id" = ( SELECT "auth"."uid"() AS "uid")) AND "private"."is_active_user"()));



ALTER TABLE "public"."application_admin_memos" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."device_tokens" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "device_tokens_delete_own" ON "public"."device_tokens" FOR DELETE USING (("auth"."uid"() = "user_id"));



CREATE POLICY "device_tokens_insert_own" ON "public"."device_tokens" FOR INSERT WITH CHECK (("auth"."uid"() = "user_id"));



CREATE POLICY "device_tokens_select_own" ON "public"."device_tokens" FOR SELECT USING (("auth"."uid"() = "user_id"));



CREATE POLICY "device_tokens_update_own" ON "public"."device_tokens" FOR UPDATE USING (("auth"."uid"() = "user_id")) WITH CHECK (("auth"."uid"() = "user_id"));



ALTER TABLE "public"."education_applications" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."educations" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."notifications" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "notifications_insert_service" ON "public"."notifications" FOR INSERT WITH CHECK (("auth"."uid"() = "user_id"));



CREATE POLICY "notifications_select_own" ON "public"."notifications" FOR SELECT USING (("auth"."uid"() = "user_id"));



CREATE POLICY "notifications_update_own" ON "public"."notifications" FOR UPDATE USING (("auth"."uid"() = "user_id")) WITH CHECK (("auth"."uid"() = "user_id"));



ALTER TABLE "public"."push_config" ENABLE ROW LEVEL SECURITY;


CREATE POLICY "push_config_select_public_key" ON "public"."push_config" FOR SELECT USING (("key" = 'vapid_public_key'::"text"));



ALTER TABLE "public"."users" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."volunteer_activities" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."volunteer_applications" ENABLE ROW LEVEL SECURITY;


ALTER TABLE "public"."withdrawn_users" ENABLE ROW LEVEL SECURITY;




ALTER PUBLICATION "supabase_realtime" OWNER TO "postgres";






ALTER PUBLICATION "supabase_realtime" ADD TABLE ONLY "public"."notifications";






GRANT USAGE ON SCHEMA "private" TO "authenticated";



REVOKE USAGE ON SCHEMA "public" FROM PUBLIC;
GRANT USAGE ON SCHEMA "public" TO "anon";
GRANT USAGE ON SCHEMA "public" TO "authenticated";
GRANT USAGE ON SCHEMA "public" TO "service_role";



GRANT ALL ON TYPE "public"."application_status" TO "authenticated";



GRANT ALL ON TYPE "public"."notification_type" TO "authenticated";



GRANT ALL ON TYPE "public"."user_role" TO "authenticated";






















































































































































REVOKE ALL ON FUNCTION "private"."is_active_user"() FROM PUBLIC;
GRANT ALL ON FUNCTION "private"."is_active_user"() TO "authenticated";



REVOKE ALL ON FUNCTION "private"."is_admin"() FROM PUBLIC;
GRANT ALL ON FUNCTION "private"."is_admin"() TO "authenticated";



REVOKE ALL ON FUNCTION "public"."approve_member"("target_user_id" "uuid", "new_member_number" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."approve_member"("target_user_id" "uuid", "new_member_number" "text") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."cancel_member_approval"("target_user_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."cancel_member_approval"("target_user_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."cancel_own_education_application"("application_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."cancel_own_education_application"("application_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."cancel_own_volunteer_application"("application_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."cancel_own_volunteer_application"("application_id" "uuid") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."cancel_registration"() FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."cancel_registration"() TO "authenticated";



GRANT SELECT,UPDATE ON TABLE "public"."notifications" TO "authenticated";



REVOKE ALL ON FUNCTION "public"."decide_education_application"("application_id" "uuid", "next_status" "public"."application_status") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."decide_education_application"("application_id" "uuid", "next_status" "public"."application_status") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."decide_volunteer_application"("application_id" "uuid", "next_status" "public"."application_status") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."decide_volunteer_application"("application_id" "uuid", "next_status" "public"."application_status") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."grant_admin"("target_user_id" "uuid", "new_member_number" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."grant_admin"("target_user_id" "uuid", "new_member_number" "text") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."set_updated_at"() FROM PUBLIC;



REVOKE ALL ON FUNCTION "public"."set_user_chip"("target_user_id" "uuid", "color" "text", "label" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."set_user_chip"("target_user_id" "uuid", "color" "text", "label" "text") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."set_user_memo"("target_user_id" "uuid", "memo_text" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."set_user_memo"("target_user_id" "uuid", "memo_text" "text") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."update_own_profile"("new_name" "text", "new_phone" "text", "new_email" "text", "new_address" "text", "new_workplace_or_school" "text", "new_birthday" "date", "new_english_name" "text", "new_address_detail" "text", "new_license_number" "text", "new_volunteer_experience" "text", "new_education_experience" "text", "new_avatar_path" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."update_own_profile"("new_name" "text", "new_phone" "text", "new_email" "text", "new_address" "text", "new_workplace_or_school" "text", "new_birthday" "date", "new_english_name" "text", "new_address_detail" "text", "new_license_number" "text", "new_volunteer_experience" "text", "new_education_experience" "text", "new_avatar_path" "text") TO "authenticated";



REVOKE ALL ON FUNCTION "public"."withdraw_current_user"() FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."withdraw_current_user"() TO "authenticated";


















GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE "public"."application_admin_memos" TO "authenticated";



GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE "public"."device_tokens" TO "authenticated";



GRANT SELECT,INSERT,UPDATE ON TABLE "public"."education_applications" TO "authenticated";



GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE "public"."educations" TO "authenticated";
GRANT SELECT ON TABLE "public"."educations" TO "anon";



GRANT SELECT ON TABLE "public"."push_config" TO "anon";
GRANT SELECT ON TABLE "public"."push_config" TO "authenticated";



GRANT SELECT,INSERT ON TABLE "public"."users" TO "authenticated";



GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE "public"."volunteer_activities" TO "authenticated";
GRANT SELECT ON TABLE "public"."volunteer_activities" TO "anon";



GRANT SELECT,INSERT,UPDATE ON TABLE "public"."volunteer_applications" TO "authenticated";



GRANT SELECT ON TABLE "public"."withdrawn_users" TO "authenticated";




































-- ---------------------------------------------------------------------------
-- Storage: 버킷과 접근 정책
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true), ('education', 'education', true), ('volunteer', 'volunteer', true)
on conflict (id) do nothing;

create policy "Admins can delete education bucket objects" on storage.objects for delete to authenticated using (((bucket_id = 'education'::text) AND private.is_admin()));
create policy "Admins can delete volunteer bucket objects" on storage.objects for delete to authenticated using (((bucket_id = 'volunteer'::text) AND private.is_admin()));
create policy "Admins can update education bucket objects" on storage.objects for update to authenticated using (((bucket_id = 'education'::text) AND private.is_admin())) with check (((bucket_id = 'education'::text) AND private.is_admin()));
create policy "Admins can update volunteer bucket objects" on storage.objects for update to authenticated using (((bucket_id = 'volunteer'::text) AND private.is_admin())) with check (((bucket_id = 'volunteer'::text) AND private.is_admin()));
create policy "Admins can upload education bucket objects" on storage.objects for insert to authenticated with check (((bucket_id = 'education'::text) AND private.is_admin()));
create policy "Admins can upload volunteer bucket objects" on storage.objects for insert to authenticated with check (((bucket_id = 'volunteer'::text) AND private.is_admin()));
create policy "Anyone can read avatars bucket objects" on storage.objects for select to public using ((bucket_id = 'avatars'::text));
create policy "Anyone can read education bucket objects" on storage.objects for select to public using ((bucket_id = 'education'::text));
create policy "Anyone can read volunteer bucket objects" on storage.objects for select to public using ((bucket_id = 'volunteer'::text));
create policy "Authenticated users can upload avatars bucket objects" on storage.objects for insert to authenticated with check (((bucket_id = 'avatars'::text) AND (auth.role() = 'authenticated'::text)));
create policy "Users can delete own avatars bucket objects" on storage.objects for delete to authenticated using (((bucket_id = 'avatars'::text) AND (owner_id = (( SELECT auth.uid() AS uid))::text)));
create policy "Users can update own avatars bucket objects" on storage.objects for update to authenticated using (((bucket_id = 'avatars'::text) AND (owner_id = (( SELECT auth.uid() AS uid))::text))) with check (((bucket_id = 'avatars'::text) AND (owner_id = (( SELECT auth.uid() AS uid))::text)));
