import { Link, useNavigate } from "react-router";
import { useState } from "react";
import { useQueryClient } from "@tanstack/react-query";
import { signOut, withdrawCurrentUser } from "../../lib/auth";
import { deleteCurrentPushSubscription } from "../../lib/pushNotifications";
import { downloadMemberCert } from "../../lib/pdfCert";
import UserAvatar from "../../components/UserAvatar";
import InstallSteps from "../../components/InstallSteps";
import { useInstallMode } from "../../hooks/useInstallMode";
import { promptInstall } from "../../lib/installPrompt";

function formatDate(iso) {
  if (!iso) return "-";
  const d = new Date(iso);
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  const day = String(d.getDate()).padStart(2, "0");
  return `${y}.${m}.${day}`;
}

export default function MyPage({ profile }) {
  const navigate = useNavigate();
  const queryClient = useQueryClient();
  const [showSignOutModal, setShowSignOutModal] = useState(false);
  const [signingOut, setSigningOut] = useState(false);
  const [showWithdrawModal, setShowWithdrawModal] = useState(false);
  const [showWithdrawFinalModal, setShowWithdrawFinalModal] = useState(false);
  const [withdrawConfirmText, setWithdrawConfirmText] = useState("");
  const [showUpdateModal, setShowUpdateModal] = useState(false);
  const [showInstallModal, setShowInstallModal] = useState(false);
  const installMode = useInstallMode();
  const [applyingUpdate, setApplyingUpdate] = useState(false);
  const [withdrawing, setWithdrawing] = useState(false);
  const [pdfLoading, setPdfLoading] = useState(false);

  async function handleSignOut() {
    setSigningOut(true);
    try {
      await deleteCurrentPushSubscription(profile.id);
    } catch (error) {
      console.warn("Push subscription cleanup failed", error);
    }
    await signOut();
    queryClient.clear();
    navigate("/", { replace: true });
  }

  async function handleWithdraw() {
    setWithdrawing(true);
    try {
      await deleteCurrentPushSubscription(profile.id);
    } catch (error) {
      console.warn("Push subscription cleanup failed", error);
    }
    await withdrawCurrentUser();
    await signOut();
    queryClient.clear();
    navigate("/", { replace: true });
  }

  async function handleApplyUpdate() {
    setApplyingUpdate(true);
    const keys = await caches.keys();
    await Promise.all(keys.map((key) => caches.delete(key)));
    window.location.reload();
  }

  return (
    <section className="grid gap-5 sm:gap-6">
      <div className="grid gap-3 sm:grid-cols-[1fr_auto] sm:items-end">
        <div className="flex items-center gap-4">
          <UserAvatar avatarPath={profile.avatar_path} />
          <div>
            <p className="mb-2 text-xs font-semibold uppercase tracking-wider text-action-default">
              내 정보
            </p>
            <h1 className="text-3xl font-bold leading-tight text-text-primary md:text-5xl">
              {profile.name}
            </h1>
          </div>
        </div>
        <div className="flex gap-2.5">
          {profile.role !== "pending" && (
            <button
              className="inline-flex min-h-[44px] cursor-pointer items-center justify-center min-w-fit rounded-xl border border-border-default bg-white px-5 font-semibold text-text-primary hover:bg-surface-subtle disabled:cursor-progress disabled:opacity-65 sm:w-auto"
              disabled={pdfLoading}
              type="button"
              onClick={async () => {
                setPdfLoading(true);
                try {
                  const blob = await downloadMemberCert(profile, true);
                  window.open(URL.createObjectURL(blob), "_blank");
                } catch (e) {
                  alert(e.message);
                } finally {
                  setPdfLoading(false);
                }
              }}
            >
              {pdfLoading ? "로딩 중" : "회원증"}
            </button>
          )}
          {profile.role === "pending" && (
            <Link
              className="inline-flex min-h-[44px] w-full items-center justify-center rounded-xl border border-border-default bg-white px-5 font-semibold text-text-primary hover:bg-surface-subtle sm:w-auto"
              to="/pending"
            >
              가입비 납부
            </Link>
          )}
          <Link
            className="inline-flex min-h-[44px] w-full items-center justify-center rounded-xl bg-action-default px-5 font-semibold text-white hover:bg-action-hover sm:w-auto"
            to="/mypage/edit"
          >
            프로필 수정
          </Link>
        </div>
      </div>
      <dl className="m-0 grid gap-4 rounded-xl border border-border-default bg-surface-base p-5 sm:p-6">
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">영문 이름</dt>
          <dd className="m-0">{profile.english_name || "-"}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">회원번호</dt>
          <dd className="m-0">{profile.member_number ?? "미부여"}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">연락처</dt>
          <dd className="m-0">{profile.phone}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">이메일</dt>
          <dd className="m-0">{profile.email}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">주소</dt>
          <dd className="m-0">{profile.address}</dd>
          <dd className="m-0">{profile.address_detail || "-"}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">근무지/학교</dt>
          <dd className="m-0">{profile.workplace_or_school || "-"}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">면허번호</dt>
          <dd className="m-0">{profile.license_number || "-"}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">생년월일</dt>
          <dd className="m-0">{profile.birthday || "-"}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">봉사활동 이력</dt>
          <dd className="m-0 whitespace-pre-line">{profile.volunteer_experience || "-"}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">교육 이력</dt>
          <dd className="m-0 whitespace-pre-line">{profile.education_experience || "-"}</dd>
        </div>
        <div className="grid grid-cols-1 gap-1.5 md:grid-cols-[120px_1fr] md:gap-3">
          <dt className="font-medium text-text-secondary">가입일</dt>
          <dd className="m-0">{formatDate(profile.created_at)}</dd>
        </div>
      </dl>
      <div className="border-t border-border-default pt-5 sm:pt-6">
        <div className="flex flex-wrap gap-2.5">
          <button
            className="inline-flex min-h-[44px] cursor-pointer items-center justify-center rounded-xl border border-transparent bg-status-error-text px-5 font-semibold text-white hover:opacity-80"
            type="button"
            onClick={() => setShowSignOutModal(true)}
          >
            로그아웃
          </button>
          {installMode !== "none" && (
            <button
              className="inline-flex min-h-[44px] cursor-pointer items-center justify-center rounded-xl border border-border-default bg-surface-base px-5 font-semibold text-text-primary hover:bg-surface-subtle"
              type="button"
              onClick={() =>
                installMode === "native"
                  ? promptInstall()
                  : setShowInstallModal(true)
              }
            >
              앱 설치
            </button>
          )}
          <button
            className="inline-flex min-h-[44px] cursor-pointer items-center justify-center rounded-xl border border-border-default bg-surface-base px-5 text-xs text-text-tertiary hover:bg-surface-subtle"
            type="button"
            aria-label="앱 캐시를 지우고 최신 화면으로 새로고침"
            onClick={() => setShowUpdateModal(true)}
          >
            앱 업데이트 적용
          </button>
        </div>
      </div>
      {showSignOutModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-4"
          onClick={() => setShowSignOutModal(false)}
        >
          <div
            className="w-full max-w-sm rounded-xl bg-surface-base p-5 shadow-lg sm:p-6"
            onClick={(event) => event.stopPropagation()}
          >
            <p className="mb-2 text-xs font-semibold uppercase tracking-wider text-status-error-text">
              로그아웃
            </p>
            <h2 className="text-lg font-bold text-text-primary">
              로그아웃할까요?
            </h2>
            <p className="mt-2 text-sm text-text-secondary">
              현재 계정에서 로그아웃하고 로그인 화면으로 이동합니다.
            </p>
            <div className="mt-5 flex gap-2.5">
              <button
                className="inline-flex min-h-[44px] flex-1 cursor-pointer items-center justify-center rounded-xl bg-status-error-text px-5 font-semibold text-white hover:opacity-80 disabled:cursor-progress disabled:opacity-65"
                disabled={signingOut}
                type="button"
                onClick={handleSignOut}
              >
                {signingOut ? "로그아웃 중" : "로그아웃"}
              </button>
              <button
                className="inline-flex min-h-[44px] flex-1 cursor-pointer items-center justify-center rounded-xl border border-border-default bg-white px-5 font-medium text-text-primary hover:bg-surface-subtle"
                disabled={signingOut}
                type="button"
                onClick={() => setShowSignOutModal(false)}
              >
                닫기
              </button>
            </div>
          </div>
        </div>
      )}

      {showInstallModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-4"
          onClick={() => setShowInstallModal(false)}
        >
          <div
            className="w-full max-w-sm rounded-xl bg-surface-base p-5 shadow-lg sm:p-6"
            onClick={(e) => e.stopPropagation()}
          >
            <h2 className="text-lg font-bold text-text-primary">
              홈 화면에 앱 설치하기
            </h2>
            <p className="mb-4 mt-1 text-sm text-text-secondary">
              설치하면 홈 화면에서 바로 열고 알림도 받을 수 있어요.
            </p>
            <InstallSteps />
            <button
              className="mt-5 inline-flex min-h-[44px] w-full cursor-pointer items-center justify-center rounded-xl border border-border-default bg-white px-5 font-medium text-text-primary hover:bg-surface-subtle"
              type="button"
              onClick={() => setShowInstallModal(false)}
            >
              닫기
            </button>
          </div>
        </div>
      )}
      {showUpdateModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-4"
          onClick={() => setShowUpdateModal(false)}
        >
          <div
            className="w-full max-w-sm rounded-xl bg-surface-base p-5 shadow-lg sm:p-6"
            onClick={(event) => event.stopPropagation()}
          >
            <p className="mb-2 text-xs font-semibold uppercase tracking-wider text-action-default">
              앱 업데이트
            </p>
            <h2 className="text-lg font-bold text-text-primary">
              최신 화면으로 다시 불러올까요?
            </h2>
            <p className="mt-2 text-sm text-text-secondary">
              업데이트 이후에는 잠시 화면이 느려질 수 있습니다. 화면이 이상하거나
              오래된 내용이 보일 때만 사용해 주세요.
            </p>
            <div className="mt-5 flex gap-2.5">
              <button
                className="inline-flex min-h-[44px] flex-1 cursor-pointer items-center justify-center rounded-xl bg-action-default px-5 font-semibold text-white hover:bg-action-hover disabled:cursor-progress disabled:opacity-65"
                disabled={applyingUpdate}
                type="button"
                onClick={handleApplyUpdate}
              >
                {applyingUpdate ? "적용 중" : "적용하기"}
              </button>
              <button
                className="inline-flex min-h-[44px] flex-1 cursor-pointer items-center justify-center rounded-xl border border-border-default bg-white px-5 font-medium text-text-primary hover:bg-surface-subtle"
                disabled={applyingUpdate}
                type="button"
                onClick={() => setShowUpdateModal(false)}
              >
                닫기
              </button>
            </div>
          </div>
        </div>
      )}

      <button
        className="inline-flex min-h-[44px] cursor-pointer items-center justify-self-center px-3 text-xs text-text-tertiary underline underline-offset-2 hover:text-status-error-text"
        type="button"
        onClick={() => setShowWithdrawModal(true)}
      >
        회원 탈퇴
      </button>

      {showWithdrawModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-4"
          onClick={() => setShowWithdrawModal(false)}
        >
          <div
            className="w-full max-w-sm rounded-xl bg-surface-base p-5 shadow-lg sm:p-6"
            onClick={(event) => event.stopPropagation()}
          >
            <p className="mb-2 text-xs font-semibold uppercase tracking-wider text-status-error-text">
              회원 탈퇴
            </p>
            <h2 className="text-lg font-bold text-text-primary">
              정말 탈퇴하시겠어요?
            </h2>
            <p className="mt-2 text-sm text-text-secondary">
              모든 개인 정보가 삭제되며 복구할 수 없습니다.
            </p>
            <div className="mt-5 flex gap-2.5">
              <button
                className="inline-flex min-h-[44px] flex-1 cursor-pointer items-center justify-center rounded-xl bg-status-error-text px-5 font-semibold text-white hover:opacity-80 disabled:cursor-progress disabled:opacity-65"
                disabled={withdrawing}
                type="button"
                onClick={() => {
                  setShowWithdrawModal(false);
                  setWithdrawConfirmText("");
                  setShowWithdrawFinalModal(true);
                }}
              >
                탈퇴 진행
              </button>
              <button
                className="inline-flex min-h-[44px] flex-1 cursor-pointer items-center justify-center rounded-xl border border-border-default bg-white px-5 font-medium text-text-primary hover:bg-surface-subtle"
                disabled={withdrawing}
                type="button"
                onClick={() => setShowWithdrawModal(false)}
              >
                닫기
              </button>
            </div>
          </div>
        </div>
      )}

      {showWithdrawFinalModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/40 p-4"
          onClick={() => setShowWithdrawFinalModal(false)}
        >
          <div
            className="w-full max-w-sm rounded-xl bg-surface-base p-5 shadow-lg sm:p-6"
            onClick={(event) => event.stopPropagation()}
          >
            <p className="mb-2 text-xs font-semibold uppercase tracking-wider text-status-error-text">
              최종 확인
            </p>
            <h2 className="text-lg font-bold text-text-primary">
              탈퇴를 최종 확정할까요?
            </h2>
            <p className="mt-2 text-sm text-text-secondary">
              이 버튼을 누르면 계정과 개인 정보가 삭제됩니다.
            </p>
            <label className="mt-4 grid gap-1.5 text-sm text-text-secondary">
              계속하려면 아래에 <strong className="text-text-primary">탈퇴</strong>를 입력해 주세요.
              <input
                className="min-h-11 w-full rounded-lg border border-border-default bg-white px-3 text-text-primary placeholder:text-text-tertiary"
                value={withdrawConfirmText}
                onChange={(event) => setWithdrawConfirmText(event.target.value)}
                placeholder="탈퇴"
                disabled={withdrawing}
              />
            </label>
            <div className="mt-5 flex gap-2.5">
              <button
                className="inline-flex min-h-[44px] flex-1 cursor-pointer items-center justify-center rounded-xl bg-status-error-text px-5 font-semibold text-white hover:opacity-80 disabled:cursor-not-allowed disabled:opacity-65"
                disabled={withdrawing || withdrawConfirmText.trim() !== "탈퇴"}
                type="button"
                onClick={handleWithdraw}
              >
                {withdrawing ? "탈퇴 중" : "최종 탈퇴"}
              </button>
              <button
                className="inline-flex min-h-[44px] flex-1 cursor-pointer items-center justify-center rounded-xl border border-border-default bg-white px-5 font-medium text-text-primary hover:bg-surface-subtle"
                disabled={withdrawing}
                type="button"
                onClick={() => setShowWithdrawFinalModal(false)}
              >
                닫기
              </button>
            </div>
          </div>
        </div>
      )}
    </section>
  );
}
