-- 테이블: 푸시 설정(push_config)

CREATE TABLE IF NOT EXISTS "public"."push_config" (
    "key" "text" NOT NULL,
    "value" "text" NOT NULL,
    "updated_at" timestamp with time zone DEFAULT "now"() NOT NULL
);


ALTER TABLE "public"."push_config" OWNER TO "postgres";

ALTER TABLE ONLY "public"."push_config"
    ADD CONSTRAINT "push_config_pkey" PRIMARY KEY ("key");

ALTER TABLE "public"."push_config" ENABLE ROW LEVEL SECURITY;
