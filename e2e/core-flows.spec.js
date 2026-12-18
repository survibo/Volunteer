import { expect, test } from '@playwright/test'

// seed.sql의 고정 ID
const VOLUNTEER_ID = '00000000-0000-0000-0000-0000000000a1'

async function login(page, label) {
  await page.goto('/login')
  await page.getByRole('button', { name: `로컬 ${label} 로그인` }).click()
  await expect(page.getByRole('link', { name: '내 정보' })).toBeVisible()
}

test('대기 회원은 가입비 안내 화면을 볼 수 있다', async ({ page }) => {
  await login(page, '대기회원')
  await page.goto('/pending')
  await expect(page.getByText('등록이 완료되었습니다')).toBeVisible()
})

test('정회원이 봉사활동을 신청하고 취소한다', async ({ page }) => {
  await login(page, '정회원')
  await page.goto(`/volunteer/${VOLUNTEER_ID}`)

  await page.getByRole('button', { name: '신청하기', exact: true }).click()
  await expect(page.getByText('신청 대기')).toBeVisible()

  await page.getByRole('button', { name: '신청 취소' }).click()
  await page.getByRole('button', { name: '취소하기' }).click()
  await expect(page.getByRole('button', { name: '신청하기', exact: true })).toBeVisible()
})

test('일반 회원은 관리자 화면에 들어갈 수 없다', async ({ page }) => {
  await login(page, '정회원')
  await page.goto('/admin')
  await expect(page).not.toHaveURL(/\/admin/)
})

test('관리자가 회원의 신청을 수락한다', async ({ browser }) => {
  const member = await browser.newPage()
  await login(member, '정회원')
  await member.goto(`/volunteer/${VOLUNTEER_ID}`)
  await member.getByRole('button', { name: '신청하기', exact: true }).click()
  await expect(member.getByText('신청 대기')).toBeVisible()
  await member.context().close()

  const admin = await browser.newPage()
  await login(admin, '관리자')
  await admin.goto(`/admin/volunteer/${VOLUNTEER_ID}/applications`)
  await expect(admin.getByText('테스트회원')).toBeVisible()
  await admin.getByRole('button', { name: '수락', exact: true }).first().click()
  await expect(admin.getByText('수락됨').first()).toBeVisible()
})

test('관리자가 게시물 알림을 보내면 바로 다시 보낼 수 없다', async ({ page }) => {
  await login(page, '관리자')
  await page.goto(`/volunteer/${VOLUNTEER_ID}`)

  await page.getByRole('button', { name: '알림 보내기' }).click()
  await page.getByRole('radio', { name: /전체 회원/ }).check()
  await page.getByRole('button', { name: /명에게 보내기/ }).dblclick()
  await expect(page.getByText(/명에게 알림을 보냈습니다/)).toBeVisible()
  await page.getByRole('button', { name: '확인' }).click()

  await page.getByRole('button', { name: '알림 보내기' }).click()
  await expect(page.getByText(/분 뒤에 다시 보낼 수 있습니다/)).toBeVisible()
  await expect(page.getByRole('button', { name: /명에게 보내기/ })).toBeDisabled()
})
