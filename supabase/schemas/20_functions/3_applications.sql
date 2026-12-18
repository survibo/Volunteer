-- 함수: 신청 취소·수락/거절 RPC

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
