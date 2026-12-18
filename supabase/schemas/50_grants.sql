-- 권한 (grant / revoke)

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
GRANT SELECT ON TABLE "public"."notifications" TO "service_role";

REVOKE ALL ON FUNCTION "public"."create_notification"("p_user_id" "uuid", "p_type" "public"."notification_type", "p_title" "text", "p_body" "text", "p_data" "jsonb") FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."decide_education_application"("application_id" "uuid", "next_status" "public"."application_status") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."decide_education_application"("application_id" "uuid", "next_status" "public"."application_status") TO "authenticated";

REVOKE ALL ON FUNCTION "public"."decide_volunteer_application"("application_id" "uuid", "next_status" "public"."application_status") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."decide_volunteer_application"("application_id" "uuid", "next_status" "public"."application_status") TO "authenticated";

REVOKE ALL ON FUNCTION "public"."grant_admin"("target_user_id" "uuid", "new_member_number" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."grant_admin"("target_user_id" "uuid", "new_member_number" "text") TO "authenticated";

REVOKE ALL ON FUNCTION "public"."invoke_send_push"() FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."notify_all_admins"("p_type" "public"."notification_type", "p_title" "text", "p_body" "text", "p_data" "jsonb") FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."notify_all_members"("p_type" "public"."notification_type", "p_title" "text", "p_body" "text", "p_data" "jsonb") FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."on_activity_created"() FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."on_admin_granted"() FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."on_application_capacity_check"() FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."on_application_decided"() FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."on_member_approved"() FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."on_user_registered"() FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."process_deadline_approaching"("p_hours" integer) FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."set_updated_at"() FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."set_user_chip"("target_user_id" "uuid", "color" "text", "label" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."set_user_chip"("target_user_id" "uuid", "color" "text", "label" "text") TO "authenticated";

REVOKE ALL ON FUNCTION "public"."save_push_subscription"("p_endpoint" "text", "p_token" "jsonb") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."save_push_subscription"("p_endpoint" "text", "p_token" "jsonb") TO "authenticated";

REVOKE ALL ON FUNCTION "private"."activity_push_recipients"("p_kind" "text", "p_activity_id" "uuid", "p_audience" "text") FROM PUBLIC;

REVOKE ALL ON FUNCTION "public"."get_activity_push_status"("p_kind" "text", "p_activity_id" "uuid") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."get_activity_push_status"("p_kind" "text", "p_activity_id" "uuid") TO "authenticated";

REVOKE ALL ON FUNCTION "public"."send_activity_push"("p_kind" "text", "p_activity_id" "uuid", "p_audience" "text", "p_message" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."send_activity_push"("p_kind" "text", "p_activity_id" "uuid", "p_audience" "text", "p_message" "text") TO "authenticated";

REVOKE ALL ON FUNCTION "public"."set_user_memo"("target_user_id" "uuid", "memo_text" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."set_user_memo"("target_user_id" "uuid", "memo_text" "text") TO "authenticated";

REVOKE ALL ON FUNCTION "public"."update_own_profile"("new_name" "text", "new_phone" "text", "new_email" "text", "new_address" "text", "new_workplace_or_school" "text", "new_birthday" "date", "new_english_name" "text", "new_address_detail" "text", "new_license_number" "text", "new_volunteer_experience" "text", "new_education_experience" "text", "new_avatar_path" "text") FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."update_own_profile"("new_name" "text", "new_phone" "text", "new_email" "text", "new_address" "text", "new_workplace_or_school" "text", "new_birthday" "date", "new_english_name" "text", "new_address_detail" "text", "new_license_number" "text", "new_volunteer_experience" "text", "new_education_experience" "text", "new_avatar_path" "text") TO "authenticated";

REVOKE ALL ON FUNCTION "public"."withdraw_current_user"() FROM PUBLIC;
GRANT ALL ON FUNCTION "public"."withdraw_current_user"() TO "authenticated";

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE "public"."application_admin_memos" TO "authenticated";

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE "public"."device_tokens" TO "authenticated";
GRANT SELECT,DELETE ON TABLE "public"."device_tokens" TO "service_role";

GRANT SELECT,INSERT,UPDATE ON TABLE "public"."education_applications" TO "authenticated";

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE "public"."educations" TO "authenticated";
GRANT SELECT ON TABLE "public"."educations" TO "anon";

GRANT SELECT ON TABLE "public"."push_config" TO "anon";
GRANT SELECT ON TABLE "public"."push_config" TO "authenticated";
GRANT SELECT ON TABLE "public"."push_config" TO "service_role";

GRANT SELECT,INSERT ON TABLE "public"."users" TO "authenticated";

GRANT SELECT,INSERT,DELETE,UPDATE ON TABLE "public"."volunteer_activities" TO "authenticated";
GRANT SELECT ON TABLE "public"."volunteer_activities" TO "anon";

GRANT SELECT,INSERT,UPDATE ON TABLE "public"."volunteer_applications" TO "authenticated";

GRANT SELECT ON TABLE "public"."withdrawn_users" TO "authenticated";
