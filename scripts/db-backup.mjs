// 운영 DB와 Storage 파일을 저장소 밖 폴더에 백업한다.
//   npm run db:backup
// 결과: ../volunteer-backups/<날짜_시간>/ (회원 개인정보가 들어 있으니 외부에 올리지 말 것)
import { execSync } from "node:child_process";
import { mkdirSync } from "node:fs";

const stamp = new Date().toISOString().slice(0, 16).replace("T", "_").replace(":", "");
const dir = `../volunteer-backups/${stamp}`;
mkdirSync(`${dir}/storage`, { recursive: true });

const run = (cmd) => execSync(cmd, { stdio: "inherit" });

run(`npx supabase db dump --linked -f ${dir}/schema.sql`);
run(`npx supabase db dump --linked --role-only -f ${dir}/roles.sql`);
// 데이터 덤프에는 public 뿐 아니라 auth(로그인 계정), storage(파일 목록)도 포함된다.
run(`npx supabase db dump --linked --data-only --use-copy -f ${dir}/data.sql`);

for (const bucket of ["avatars", "education", "volunteer"]) {
  run(`npx supabase storage cp -r ss:///${bucket} ${dir}/storage --linked --experimental`);
}

console.log(`\n백업 완료: ${dir}`);
