// 로컬 DB에 연결된 개발 서버를 연다. 로컬 DB가 꺼져 있으면 먼저 켠다.
//   npm run dev            평소 개발 (테스트 계정 로그인 버튼 제공)
//   npm run dev -- --sw    서비스워커까지 켜서 푸시·설치를 시험할 때
// 운영 DB 화면을 봐야 하면 npm run dev:prod 를 쓴다.
import { spawn, spawnSync } from "node:child_process";

async function isLocalDbUp() {
  try {
    await fetch("http://127.0.0.1:54321/auth/v1/health", {
      signal: AbortSignal.timeout(2000),
    });
    return true;
  } catch {
    return false;
  }
}

if (!(await isLocalDbUp())) {
  console.log("로컬 DB를 시작합니다. 처음에는 몇 분 걸릴 수 있습니다...");
  const started = spawnSync("npm run db:start", { shell: true, stdio: "inherit" });
  if (started.status !== 0) {
    console.error(
      "\n로컬 DB를 시작하지 못했습니다. Docker Desktop이 켜져 있는지 확인하세요." +
        "\n운영 DB로 화면만 보려면: npm run dev:prod",
    );
    process.exit(1);
  }
}

const args = process.argv.slice(2);
const withServiceWorker = args.includes("--sw");
const viteArgs = args.filter((arg) => arg !== "--sw").join(" ");

const vite = spawn(`npx vite --mode localdb ${viteArgs}`, {
  shell: true,
  stdio: "inherit",
  env: { ...process.env, ...(withServiceWorker ? { VITE_DEV_SW: "true" } : {}) },
});
vite.on("exit", (code) => process.exit(code ?? 0));
