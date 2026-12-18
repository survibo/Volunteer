-- 테이블: 알림(notifications), 푸시 기기(device_tokens), 관리자 수동 알림 발송 기록(activity_push_sends)

CREATE TABLE IF NOT EXISTS "public"."notifications" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "type" "public"."notification_type" NOT NULL,
    "title" "text" NOT NULL,
    "body" "text",
    "data" "jsonb",
    "is_read" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "read_at" timestamp with time zone
);


ALTER TABLE "public"."notifications" OWNER TO "postgres";

CREATE TABLE IF NOT EXISTS "public"."device_tokens" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "user_id" "uuid" NOT NULL,
    "endpoint" "text" NOT NULL,
    "token" "jsonb" NOT NULL,
    "platform" "text" NOT NULL,
    "created_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "device_tokens_platform_check" CHECK (("platform" = ANY (ARRAY['web'::"text", 'ios'::"text", 'android'::"text"])))
);


ALTER TABLE "public"."device_tokens" OWNER TO "postgres";

ALTER TABLE ONLY "public"."device_tokens"
    ADD CONSTRAINT "device_tokens_pkey" PRIMARY KEY ("id");

ALTER TABLE ONLY "public"."device_tokens"
    ADD CONSTRAINT "device_tokens_user_id_endpoint_key" UNIQUE ("user_id", "endpoint");

ALTER TABLE ONLY "public"."notifications"
    ADD CONSTRAINT "notifications_pkey" PRIMARY KEY ("id");

CREATE INDEX "idx_device_tokens_user" ON "public"."device_tokens" USING "btree" ("user_id");

CREATE INDEX "idx_notifications_deadline_dedup" ON "public"."notifications" USING "btree" ("type", (("data" ->> 'activity_id'::"text")), (("data" ->> 'hours'::"text")));

CREATE INDEX "idx_notifications_type" ON "public"."notifications" USING "btree" ("type");

CREATE INDEX "idx_notifications_unread" ON "public"."notifications" USING "btree" ("user_id") WHERE (NOT "is_read");

CREATE INDEX "idx_notifications_user" ON "public"."notifications" USING "btree" ("user_id", "created_at" DESC);

ALTER TABLE ONLY "public"."device_tokens"
    ADD CONSTRAINT "device_tokens_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;

ALTER TABLE ONLY "public"."notifications"
    ADD CONSTRAINT "notifications_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE CASCADE;

ALTER TABLE "public"."device_tokens" ENABLE ROW LEVEL SECURITY;

ALTER TABLE "public"."notifications" ENABLE ROW LEVEL SECURITY;

-- 관리자가 활동별로 직접 보낸 알림의 기록. 중복 발송 방지와 "마지막 발송" 표시에 쓴다.
-- 클라이언트는 이 테이블을 직접 읽거나 쓰지 않는다(함수로만 접근하므로 권한·정책이 없다).
CREATE TABLE IF NOT EXISTS "public"."activity_push_sends" (
    "id" "uuid" DEFAULT "gen_random_uuid"() NOT NULL,
    "kind" "text" NOT NULL,
    "activity_id" "uuid" NOT NULL,
    "audience" "text" NOT NULL,
    "message" "text" NOT NULL,
    "recipient_count" integer NOT NULL,
    "sent_by" "uuid",
    "sent_at" timestamp with time zone DEFAULT "now"() NOT NULL,
    CONSTRAINT "activity_push_sends_kind_check" CHECK (("kind" = ANY (ARRAY['volunteer'::"text", 'education'::"text"]))),
    CONSTRAINT "activity_push_sends_audience_check" CHECK (("audience" = ANY (ARRAY['not_applied'::"text", 'accepted'::"text", 'all'::"text"])))
);


ALTER TABLE "public"."activity_push_sends" OWNER TO "postgres";

ALTER TABLE ONLY "public"."activity_push_sends"
    ADD CONSTRAINT "activity_push_sends_pkey" PRIMARY KEY ("id");

CREATE INDEX "idx_activity_push_sends_activity" ON "public"."activity_push_sends" USING "btree" ("kind", "activity_id", "sent_at" DESC);

ALTER TABLE ONLY "public"."activity_push_sends"
    ADD CONSTRAINT "activity_push_sends_sent_by_fkey" FOREIGN KEY ("sent_by") REFERENCES "public"."users"("id") ON DELETE SET NULL;

ALTER TABLE "public"."activity_push_sends" ENABLE ROW LEVEL SECURITY;
