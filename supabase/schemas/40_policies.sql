-- RLS 정책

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

CREATE POLICY "device_tokens_delete_own" ON "public"."device_tokens" FOR DELETE USING (("auth"."uid"() = "user_id"));

CREATE POLICY "device_tokens_insert_own" ON "public"."device_tokens" FOR INSERT WITH CHECK (("auth"."uid"() = "user_id"));

CREATE POLICY "device_tokens_select_own" ON "public"."device_tokens" FOR SELECT USING (("auth"."uid"() = "user_id"));

CREATE POLICY "device_tokens_update_own" ON "public"."device_tokens" FOR UPDATE USING (("auth"."uid"() = "user_id")) WITH CHECK (("auth"."uid"() = "user_id"));

CREATE POLICY "notifications_insert_service" ON "public"."notifications" FOR INSERT WITH CHECK (("auth"."uid"() = "user_id"));

CREATE POLICY "notifications_select_own" ON "public"."notifications" FOR SELECT USING (("auth"."uid"() = "user_id"));

CREATE POLICY "notifications_update_own" ON "public"."notifications" FOR UPDATE USING (("auth"."uid"() = "user_id")) WITH CHECK (("auth"."uid"() = "user_id"));

CREATE POLICY "push_config_select_public_key" ON "public"."push_config" FOR SELECT USING (("key" = 'vapid_public_key'::"text"));
