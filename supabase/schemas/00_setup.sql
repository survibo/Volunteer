-- 스키마, 확장, enum 타입, 기본 권한

-- 운영 DB의 public 스키마에는 기본 권한이 없다. 새 객체의 권한은 50_grants.sql에서 명시적으로 준다.
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated, service_role;
alter default privileges for role postgres in schema public revoke all on sequences from anon, authenticated, service_role;
alter default privileges for role postgres in schema public revoke all on functions from anon, authenticated, service_role;
alter default privileges for role postgres revoke execute on functions from public;

CREATE EXTENSION IF NOT EXISTS "pg_net" WITH SCHEMA "extensions";

CREATE SCHEMA IF NOT EXISTS "private";


ALTER SCHEMA "private" OWNER TO "postgres";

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
    'activity_capacity_full',
    'activity_reminder'
);


ALTER TYPE "public"."notification_type" OWNER TO "postgres";

CREATE TYPE "public"."user_role" AS ENUM (
    'pending',
    'member',
    'admin'
);


ALTER TYPE "public"."user_role" OWNER TO "postgres";
