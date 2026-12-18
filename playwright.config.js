import { defineConfig, devices } from '@playwright/test'

// 화면(E2E) 테스트. 로컬 Docker DB와 seed 계정이 필요하다: npm run test:e2e
export default defineConfig({
  testDir: 'e2e',
  fullyParallel: false,
  workers: 1,
  // 테스트가 DB 상태를 바꾸므로 재시도하면 다른 이유로 실패한다. 재시도하지 않는다.
  retries: 0,
  reporter: process.env.CI ? [['github'], ['html', { open: 'never' }]] : 'list',
  use: {
    baseURL: 'http://localhost:5175',
    trace: 'retain-on-failure',
    serviceWorkers: 'block',
  },
  projects: [{ name: 'mobile', use: { ...devices['Pixel 7'] } }],
  webServer: {
    // 평소 쓰는 개발 서버(5173)와 섞이지 않도록 전용 포트를 쓴다.
    command: 'npm run dev:local -- --port 5175 --strictPort',
    url: 'http://localhost:5175',
    reuseExistingServer: !process.env.CI,
    timeout: 60_000,
  },
})
