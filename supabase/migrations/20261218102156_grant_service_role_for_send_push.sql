-- send-push Edge Function은 service_role로 DB를 읽는다.
-- public 스키마에 기본 권한이 없어 service_role이 테이블을 읽지 못했고,
-- 그 결과 푸시 발송이 항상 500으로 실패하고 있었다. 필요한 최소 권한만 부여한다.

grant select on table public.push_config   to service_role;
grant select on table public.notifications to service_role;
grant select, delete on table public.device_tokens to service_role;
