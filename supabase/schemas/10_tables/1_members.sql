-- 테이블: 회원(users), 탈퇴 회원(withdrawn_users)

CREATE TABLE IF NOT EXISTS "public"."users" (
    "id" "uuid" NOT NULL,
    "role" "public"."user_role" DEFAULT 'pending'::"public"."user_role" NOT NULL,
    "member_number" "text",
    "name" "text" NOT NULL,
    "phone" "text" NOT NULL,
    "email" "text" NOT NULL,
    "address" "text" NOT NULL,
    "address_detail" "text" DEFAULT ''::"text" NOT NULL,
    "workplace_or_school" "text" NOT NULL,
    "license_number" "text",
    "volunteer_experience" "text",
    "education_experience" "text",
    "avatar_path" "text",
    "approved_at" timestamp with time zone,
    "approved_by" "uuid",
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "birthday" "date" NOT NULL,
    "user_chip" "text",
    "memo" "text",
    "english_name" "text",
    CONSTRAINT "users_approval_metadata_check" CHECK (((("role" = ANY (ARRAY['member'::"public"."user_role", 'admin'::"public"."user_role"])) AND ("approved_at" IS NOT NULL)) OR (("role" = 'pending'::"public"."user_role") AND ("approved_at" IS NULL) AND ("approved_by" IS NULL)))),
    CONSTRAINT "users_english_name_not_blank_check" CHECK ((("english_name" IS NULL) OR ("btrim"("english_name") <> ''::"text"))),
    CONSTRAINT "users_member_number_format_check" CHECK ((("member_number" IS NULL) OR ("member_number" ~ '^\d{2}-\d{4}$'::"text"))),
    CONSTRAINT "users_member_number_required_for_member_check" CHECK (((("role" = ANY (ARRAY['member'::"public"."user_role", 'admin'::"public"."user_role"])) AND ("member_number" IS NOT NULL) AND ("approved_at" IS NOT NULL)) OR (("role" = 'pending'::"public"."user_role") AND ("member_number" IS NULL))))
);


ALTER TABLE "public"."users" OWNER TO "postgres";

CREATE TABLE IF NOT EXISTS "public"."withdrawn_users" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid",
    "role" "public"."user_role" NOT NULL,
    "member_number" "text",
    "name" "text" NOT NULL,
    "phone" "text" NOT NULL,
    "email" "text" NOT NULL,
    "volunteer_experience" "text",
    "education_experience" "text",
    "withdrawn_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "withdrawn_users_member_number_format_check" CHECK ((("member_number" IS NULL) OR ("member_number" ~ '^\d{2}-\d{4}$'::"text"))),
    CONSTRAINT "withdrawn_users_role_check" CHECK (("role" = ANY (ARRAY['pending'::"public"."user_role", 'member'::"public"."user_role"])))
);


ALTER TABLE "public"."withdrawn_users" OWNER TO "postgres";

ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_member_number_key" UNIQUE ("member_number");

ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."withdrawn_users"
    ADD CONSTRAINT "withdrawn_users_pkey" PRIMARY KEY ("id");

CREATE INDEX "users_approved_by_idx" ON "public"."users" USING "btree" ("approved_by");

CREATE UNIQUE INDEX "users_email_unique_idx" ON "public"."users" USING "btree" ("email");

CREATE INDEX "users_role_idx" ON "public"."users" USING "btree" ("role");

CREATE INDEX "withdrawn_users_email_idx" ON "public"."withdrawn_users" USING "btree" ("email");

CREATE INDEX "withdrawn_users_withdrawn_at_idx" ON "public"."withdrawn_users" USING "btree" ("withdrawn_at" DESC);

ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_approved_by_fkey" FOREIGN KEY ("approved_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE ONLY "public"."users"
    ADD CONSTRAINT "users_id_fkey" FOREIGN KEY ("id") REFERENCES "auth"."users"("id") ON DELETE CASCADE;

ALTER TABLE "public"."users" ENABLE ROW LEVEL SECURITY;

ALTER TABLE "public"."withdrawn_users" ENABLE ROW LEVEL SECURITY;
