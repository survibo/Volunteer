-- 함수: 회원 승인·관리자 지정·프로필·탈퇴 RPC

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
