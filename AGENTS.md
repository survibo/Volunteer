Design for mobile first (phone screen as baseline).
Ensure layout does not break on desktop — use responsive design.

Don't use TDD if user doesn't comment
Use UTF-8
ASK as text

Behavioral guidelines to reduce common LLM coding mistakes. Merge with project-specific instructions as needed.

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

## 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:

## DB 변경 규칙 (Supabase)

운영 DB에는 회원 실데이터가 있다. 아래 규칙을 반드시 지킨다.

- 운영 DB를 직접 수정하지 않는다. MCP(`.mcp.json`)는 읽기 전용이며 조회·로그·보안 점검에만 쓴다.
- 스키마는 선언형으로 관리한다. `supabase/schemas/`가 "원하는 최종 상태"이고, `supabase/migrations/`는 거기서 생성한 적용 이력이다. 기존 마이그레이션 파일은 수정하지 않는다.
- 스키마를 바꾸는 순서: `npm run db:start` → `supabase/schemas/`의 해당 파일 수정 → `npm run db:diff -- <이름>`으로 마이그레이션 생성 → **생성된 SQL을 읽고 검토** → `npm run db:reset` → `npm run test:db`.
- **함수 실행 권한(`grant/revoke execute`)은 diff가 감지하지 못한다(확인됨).** 함수를 추가하거나 권한을 바꾸면 `50_grants.sql`을 고치는 것과 별개로 같은 문장을 마이그레이션에 직접 쓰고, `permissions.test.sql`의 허용 목록을 갱신한다. 테이블 권한은 diff가 잡는다.
- diff가 잡지 못하는 것은 `npx supabase migration new <이름>`으로 직접 쓴다: 데이터 변경(insert/update/delete), `storage` 스키마(버킷·정책), 스키마 단위 권한, 기본 권한(default privileges), publication, 확장(extension)과 예약 작업(`cron.schedule`). 컬럼 이름 변경은 diff가 삭제 후 추가로 만들어 데이터를 지우므로 직접 `rename`으로 고쳐 쓴다.
- 스키마 파일 구성 (필요한 파일만 읽으면 된다):
  - `00_setup.sql` 확장·enum·기본 권한
  - `10_tables/` 테이블·제약·인덱스 — `1_members` `2_activities` `3_applications` `4_notifications` `5_push`
  - `20_functions/` 함수 — `0_access`(권한 판별) `1_members` `3_applications` `4_notifications` `5_push`
  - `30_triggers.sql` `40_policies.sql`(RLS) `50_grants.sql`(권한)
- `npm run db:check`는 스키마 파일과 마이그레이션이 같은 DB를 만드는지 확인한다(CI에서도 실행).
- 운영 반영은 `main` 머지 시 GitHub Actions(`deploy-db.yml`)가 한다. 손으로 `db push` 하지 않는다.
- 운영 스키마를 바꾸는 변경을 머지하기 전에 `npm run db:backup`을 실행한다(무료 요금제라 자동 백업이 없다).
- public 스키마에는 기본 권한이 없다. 새 테이블·함수는 마이그레이션에서 필요한 역할에만 명시적으로 `grant` 하고, 테이블은 RLS를 켠다. 클라이언트가 호출하지 않는 함수(트리거, 내부 헬퍼)는 `anon`/`authenticated`에 `execute`를 주지 않는다.
- 운영 데이터를 로컬에 넣을 때는 `npm run db:restore-local -- <백업 폴더>`만 쓴다(실제 회원에게 푸시가 나가지 않도록 처리되어 있다).

## 개발·검증 절차

- 로컬 개발: `npm run dev` (로컬 DB가 꺼져 있으면 켜고, 로컬 DB + 테스트 계정 로그인 버튼으로 연다). 서비스워커는 꺼져 있으며 푸시·설치를 시험할 때만 `npm run dev -- --sw`.
- `npm run dev:prod`는 운영 DB를 보므로 화면 확인용으로만 쓴다(화면 왼쪽 아래에 '운영 DB 연결됨' 표시).
- 변경 후 확인: `npm run lint`, `npm test`(단위), `npm run test:db`(DB 권한), `npm run test:e2e`(화면, 로컬 DB를 초기화함).
- `main`에는 직접 푸시하지 않는다. 브랜치 → PR → CI 통과 → 머지.
- 새 테이블·RPC·정책을 추가하면 `supabase/tests/database/permissions.test.sql`에 권한 테스트를 같이 추가한다.
