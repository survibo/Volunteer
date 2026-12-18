// 백업을 "로컬" Docker DB에 복원한다. 운영 DB에는 절대 접속하지 않는다.
//   npm run db:restore-local -- ../volunteer-backups/<폴더>
// 로컬 DB를 초기화한 뒤 데이터를 넣고, 로컬에서 실제 회원에게 푸시가 나가지 않도록
// send_push_url을 비운다.
import { execSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";

const dir = process.argv[2];
const dataFile = `${dir}/data.sql`;
if (!dir || !existsSync(dataFile)) {
  console.error("사용법: npm run db:restore-local -- <백업 폴더>  (data.sql이 있어야 함)");
  process.exit(1);
}

const psql =
  "docker exec -i -e PGPASSWORD=postgres supabase_db_volunteer psql -h 127.0.0.1 -U supabase_admin -d postgres -q";
const sql = (text) => execSync(psql, { input: text, stdio: ["pipe", "inherit", "inherit"] });

// seed 계정이 실데이터와 충돌(회원번호 등)하지 않도록 seed 없이 초기화한다.
execSync("npx supabase db reset --no-seed", { stdio: "inherit" });

sql(`
  alter table public.notifications disable trigger trg_notifications_send_push;
  set session_replication_role = replica;
  delete from storage.buckets;
  delete from public.push_config;
`);

// 로컬 auth/storage 버전이 운영보다 낮으면 빈 테이블 몇 개에서 오류가 나지만 무시해도 된다.
execSync(psql, { input: readFileSync(dataFile), stdio: ["pipe", "inherit", "ignore"], maxBuffer: 1 << 30 });

sql(`
  update public.push_config set value = '' where key = 'send_push_url';
  delete from public.push_config where key = 'send_push_secret';
  insert into public.push_config (key, value)
  values ('send_push_secret', encode(extensions.gen_random_bytes(32), 'hex'));
  alter table public.notifications enable trigger trg_notifications_send_push;
  select 'users' as "table", count(*) from public.users
  union all select 'volunteer_applications', count(*) from public.volunteer_applications
  union all select 'education_applications', count(*) from public.education_applications
  union all select 'auth.users', count(*) from auth.users
  union all select 'storage.objects', count(*) from storage.objects;
`);

console.log("\n로컬 복원 완료. 이미지 파일은 복원하지 않는다(목록만 복원).");
