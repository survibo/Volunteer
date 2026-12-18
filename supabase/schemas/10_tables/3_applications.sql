-- 테이블: 신청(volunteer/education_applications), 관리자 메모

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

ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_education_application_id_key" UNIQUE ("education_application_id");

ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_volunteer_application_id_key" UNIQUE ("volunteer_application_id");

ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_unique_user_education" UNIQUE ("education_id", "user_id");

ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_unique_user_activity" UNIQUE ("volunteer_activity_id", "user_id");

CREATE INDEX "education_applications_cancelled_by_idx" ON "public"."education_applications" USING "btree" ("cancelled_by");

CREATE INDEX "education_applications_created_at_idx" ON "public"."education_applications" USING "btree" ("created_at" DESC);

CREATE INDEX "education_applications_decided_by_idx" ON "public"."education_applications" USING "btree" ("decided_by");

CREATE INDEX "education_applications_education_status_idx" ON "public"."education_applications" USING "btree" ("education_id", "status");

CREATE INDEX "education_applications_user_status_idx" ON "public"."education_applications" USING "btree" ("user_id", "status");

CREATE INDEX "volunteer_applications_activity_status_idx" ON "public"."volunteer_applications" USING "btree" ("volunteer_activity_id", "status");

CREATE INDEX "volunteer_applications_cancelled_by_idx" ON "public"."volunteer_applications" USING "btree" ("cancelled_by");

CREATE INDEX "volunteer_applications_created_at_idx" ON "public"."volunteer_applications" USING "btree" ("created_at" DESC);

CREATE INDEX "volunteer_applications_decided_by_idx" ON "public"."volunteer_applications" USING "btree" ("decided_by");

CREATE INDEX "volunteer_applications_user_status_idx" ON "public"."volunteer_applications" USING "btree" ("user_id", "status");

ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_education_application_id_fkey" FOREIGN KEY ("education_application_id") REFERENCES "public"."education_applications"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."application_admin_memos"
    ADD CONSTRAINT "application_admin_memos_volunteer_application_id_fkey" FOREIGN KEY ("volunteer_application_id") REFERENCES "public"."volunteer_applications"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_cancelled_by_fkey" FOREIGN KEY ("cancelled_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_decided_by_fkey" FOREIGN KEY ("decided_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_education_id_fkey" FOREIGN KEY ("education_id") REFERENCES "public"."educations"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."education_applications"
    ADD CONSTRAINT "education_applications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_cancelled_by_fkey" FOREIGN KEY ("cancelled_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_decided_by_fkey" FOREIGN KEY ("decided_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."volunteer_applications"
    ADD CONSTRAINT "volunteer_applications_volunteer_activity_id_fkey" FOREIGN KEY ("volunteer_activity_id") REFERENCES "public"."volunteer_activities"("id") ON DELETE CASCADE;

ALTER TABLE "public"."application_admin_memos" ENABLE ROW LEVEL SECURITY;

ALTER TABLE "public"."education_applications" ENABLE ROW LEVEL SECURITY;

ALTER TABLE "public"."volunteer_applications" ENABLE ROW LEVEL SECURITY;
