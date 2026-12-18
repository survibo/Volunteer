// supabase/schemas/ (원하는 상태)와 supabase/migrations/ (실제 적용 이력)가 같은 DB를 만드는지 확인한다.
// 다르면 스키마 파일만 고치고 마이그레이션을 만들지 않았거나, 그 반대라는 뜻이다.
//   npm run db:check
import { spawnSync } from "node:child_process";

const result = spawnSync("npx supabase db diff --schema public,private", {
  shell: true,
  encoding: "utf8",
});
const output = `${result.stdout}\n${result.stderr}`;

if (result.status === 0 && output.includes("No schema changes found")) {
  console.log("스키마 파일과 마이그레이션이 일치합니다.");
  process.exit(0);
}

console.error(output);
console.error("\n스키마 파일과 마이그레이션이 다릅니다. `npm run db:diff -- <이름>`으로 마이그레이션을 만드세요.");
process.exit(1);
