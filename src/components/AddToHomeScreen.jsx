import { useEffect, useState } from "react";
import { useLocation } from "react-router";
import { X } from "lucide-react";
import { useCurrentProfile } from "../hooks/useCurrentProfile";
import { promptInstall } from "../lib/installPrompt";
import { useInstallMode } from "../hooks/useInstallMode";
import InstallSteps from "./InstallSteps";

const SNOOZE_KEY = "install_prompt_snoozed_until";
const SNOOZE_MS = 14 * 24 * 60 * 60 * 1000;

// 로그인한 회원에게 화면 아래에서 앱 설치를 권한다.
// 닫으면 2주 동안 다시 띄우지 않고, 그 뒤에도 '내 정보'에서 언제든 설치할 수 있다.
export default function AddToHomeScreen() {
  const mode = useInstallMode();
  const location = useLocation();
  const { data: profile } = useCurrentProfile();
  const [ready, setReady] = useState(false);
  const [showSteps, setShowSteps] = useState(false);
  const [snoozed, setSnoozed] = useState(
    () => Number(localStorage.getItem(SNOOZE_KEY) ?? 0) > Date.now(),
  );

  useEffect(() => {
    const timer = setTimeout(() => setReady(true), 1500);
    return () => clearTimeout(timer);
  }, []);

  // 입력 중인 화면(가입, 프로필 수정)은 가리지 않는다.
  const busyPage = /^\/(register|mypage\/edit)/.test(location.pathname);

  if (mode === "none" || !profile || !ready || snoozed || busyPage) return null;

  function handleSnooze() {
    localStorage.setItem(SNOOZE_KEY, String(Date.now() + SNOOZE_MS));
    setSnoozed(true);
  }

  return (
    <div className="fixed bottom-4 left-4 right-4 z-40 mx-auto max-w-md animate-fade-in-up pb-[env(safe-area-inset-bottom)]">
      <div className="rounded-2xl border border-border-default bg-surface-base p-4 shadow-lg">
        <div className="flex items-center gap-3">
          <img
            src="/pwa-192x192.png"
            alt=""
            className="h-11 w-11 shrink-0 rounded-xl border border-border-default"
          />
          <div className="min-w-0 flex-1">
            <p className="text-sm font-semibold text-text-primary">
              K-SPARA 앱으로 쓰기
            </p>
            <p className="mt-0.5 text-xs leading-snug text-text-secondary">
              홈 화면에서 바로 열고, 알림도 받을 수 있어요.
            </p>
          </div>
          <button
            type="button"
            onClick={handleSnooze}
            aria-label="닫기"
            className="flex h-9 w-9 shrink-0 items-center justify-center self-start rounded-full text-text-tertiary hover:bg-surface-subtle hover:text-text-primary"
          >
            <X size={16} />
          </button>
        </div>

        {mode === "native" ? (
          <button
            type="button"
            onClick={promptInstall}
            className="mt-3 min-h-11 w-full rounded-xl bg-action-default text-sm font-semibold text-white hover:bg-action-hover"
          >
            앱 설치
          </button>
        ) : showSteps ? (
          <div className="mt-3 border-t border-border-default pt-3">
            <InstallSteps />
          </div>
        ) : (
          <button
            type="button"
            onClick={() => setShowSteps(true)}
            className="mt-3 min-h-11 w-full rounded-xl bg-action-default text-sm font-semibold text-white hover:bg-action-hover"
          >
            설치 방법 보기
          </button>
        )}
      </div>
    </div>
  );
}
