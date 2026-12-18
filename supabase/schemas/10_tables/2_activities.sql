-- 테이블: 봉사활동(volunteer_activities), 교육(educations)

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

ALTER TABLE ONLY "public"."educations"
    ADD CONSTRAINT "educations_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."volunteer_activities"
    ADD CONSTRAINT "volunteer_activities_pkey" PRIMARY KEY ("id");

CREATE INDEX "educations_created_by_idx" ON "public"."educations" USING "btree" ("created_by");

CREATE INDEX "educations_deadline_idx" ON "public"."educations" USING "btree" ("application_deadline");

CREATE INDEX "educations_starts_at_idx" ON "public"."educations" USING "btree" ("starts_at");

CREATE INDEX "educations_updated_by_idx" ON "public"."educations" USING "btree" ("updated_by");

CREATE INDEX "volunteer_activities_created_by_idx" ON "public"."volunteer_activities" USING "btree" ("created_by");

CREATE INDEX "volunteer_activities_deadline_idx" ON "public"."volunteer_activities" USING "btree" ("application_deadline");

CREATE INDEX "volunteer_activities_starts_at_idx" ON "public"."volunteer_activities" USING "btree" ("starts_at");

CREATE INDEX "volunteer_activities_updated_by_idx" ON "public"."volunteer_activities" USING "btree" ("updated_by");

ALTER TABLE ONLY "public"."educations"
    ADD CONSTRAINT "educations_created_by_fkey" FOREIGN KEY ("created_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."educations"
    ADD CONSTRAINT "educations_updated_by_fkey" FOREIGN KEY ("updated_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."volunteer_activities"
    ADD CONSTRAINT "volunteer_activities_created_by_fkey" FOREIGN KEY ("created_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."volunteer_activities"
    ADD CONSTRAINT "volunteer_activities_updated_by_fkey" FOREIGN KEY ("updated_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE "public"."educations" ENABLE ROW LEVEL SECURITY;

ALTER TABLE "public"."volunteer_activities" ENABLE ROW LEVEL SECURITY;
