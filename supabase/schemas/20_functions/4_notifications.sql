-- 함수: 알림 생성 헬퍼와 알림 트리거 함수 (클라이언트 호출 불가)

CREATE OR REPLACE FUNCTION "public"."create_notification"("p_user_id" "uuid", "p_type" "public"."notification_type", "p_title" "text", "p_body" "text" DEFAULT NULL::"text", "p_data" "jsonb" DEFAULT NULL::"jsonb") RETURNS "public"."notifications"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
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

CREATE OR REPLACE FUNCTION "public"."notify_all_admins"("p_type" "public"."notification_type", "p_title" "text", "p_body" "text" DEFAULT NULL::"text", "p_data" "jsonb" DEFAULT NULL::"jsonb") RETURNS "void"
    LANGUAGE "plpgsql" SECURITY DEFINER
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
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
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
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
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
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
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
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
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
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
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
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
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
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
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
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
    SET "search_path" TO 'public', 'extensions', 'pg_temp'
    AS $$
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
$$;


ALTER FUNCTION "public"."process_deadline_approaching"("p_hours" integer) OWNER TO "postgres";
