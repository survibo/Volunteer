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
- 스키마의 유일한 기준은 `supabase/migrations/`이다. 기존 마이그레이션 파일은 수정하지 않고, 변경은 `npx supabase migration new <이름>`으로 새 파일을 만든다.
- 개발과 검증은 로컬 Docker DB에서 한다: `npm run db:start` → 마이그레이션 작성 → `npm run db:reset`으로 처음부터 적용되는지 확인.
- 운영 반영은 `main` 머지 시 GitHub Actions(`deploy-db.yml`)가 한다. 손으로 `db push` 하지 않는다.
- 운영 스키마를 바꾸는 변경을 머지하기 전에 `npm run db:backup`을 실행한다(무료 요금제라 자동 백업이 없다).
- public 스키마에는 기본 권한이 없다. 새 테이블·함수는 마이그레이션에서 필요한 역할에만 명시적으로 `grant` 하고, 테이블은 RLS를 켠다. 클라이언트가 호출하지 않는 함수(트리거, 내부 헬퍼)는 `anon`/`authenticated`에 `execute`를 주지 않는다.
- 운영 데이터를 로컬에 넣을 때는 `npm run db:restore-local -- <백업 폴더>`만 쓴다(실제 회원에게 푸시가 나가지 않도록 처리되어 있다).

## 개발·검증 절차

- 로컬 개발: `npm run db:start` 후 `npm run dev:local` (로컬 DB + 테스트 계정 로그인 버튼). `npm run dev`는 운영 DB를 보므로 화면 확인용으로만 쓴다.
- 변경 후 확인: `npm run lint`, `npm test`(단위), `npm run test:db`(DB 권한), `npm run test:e2e`(화면, 로컬 DB를 초기화함).
- `main`에는 직접 푸시하지 않는다. 브랜치 → PR → CI 통과 → 머지.
- 새 테이블·RPC·정책을 추가하면 `supabase/tests/database/permissions.test.sql`에 권한 테스트를 같이 추가한다.
