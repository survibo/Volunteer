-- 트리거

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

CREATE OR REPLACE TRIGGER "trg_notifications_send_push" AFTER INSERT ON "public"."notifications" REFERENCING NEW TABLE AS "inserted" FOR EACH STATEMENT EXECUTE FUNCTION "public"."invoke_send_push"();

CREATE OR REPLACE TRIGGER "trg_user_registered_notify" AFTER INSERT ON "public"."users" FOR EACH ROW WHEN (("new"."role" = 'pending'::"public"."user_role")) EXECUTE FUNCTION "public"."on_user_registered"();

CREATE OR REPLACE TRIGGER "trg_volunteer_activity_created_notify" AFTER INSERT ON "public"."volunteer_activities" FOR EACH ROW EXECUTE FUNCTION "public"."on_activity_created"();

CREATE OR REPLACE TRIGGER "trg_volunteer_application_decided_notify" AFTER UPDATE OF "status" ON "public"."volunteer_applications" FOR EACH ROW WHEN ((("old"."status" IS DISTINCT FROM "new"."status") AND ("new"."status" = ANY (ARRAY['accepted'::"public"."application_status", 'rejected'::"public"."application_status"])))) EXECUTE FUNCTION "public"."on_application_decided"();

CREATE OR REPLACE TRIGGER "trg_volunteer_capacity_check" AFTER UPDATE OF "status" ON "public"."volunteer_applications" FOR EACH ROW WHEN ((("new"."status" = 'accepted'::"public"."application_status") AND ("old"."status" IS DISTINCT FROM 'accepted'::"public"."application_status"))) EXECUTE FUNCTION "public"."on_application_capacity_check"();
