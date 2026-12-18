import { useState } from "react";
import { BellRing } from "lucide-react";
import { usePushNotifications } from "../hooks/usePushNotifications";

const SNOOZE_KEY = "push_prompt_snoozed_until";
const SNOOZE_MS = 14 * 24 * 60 * 60 * 1000;

// 푸시를 켤 수 있는데 아직 켜지 않은 회원에게 한 번 탭으로 켜도록 안내한다.
// "나중에"를 누르면 2주 동안 다시 묻지 않는다.
export default function PushPrompt({ userId }) {
  const push = usePushNotifications(userId);
  const [snoozed, setSnoozed] = useState(
    () => Number(localStorage.getItem(SNOOZE_KEY) ?? 0) > Date.now(),
  );

  const status = push.data;
  if (
    snoozed ||
    !status ||
    status.supportError ||
    status.enabled ||
    status.permission === "denied"
  ) {
    return null;
  }

  function handleSnooze() {
    localStorage.setItem(SNOOZE_KEY, String(Date.now() + SNOOZE_MS));
    setSnoozed(true);
  }

  return (
    <div className="mb-6 rounded-xl border border-primary-200 bg-primary-50 p-4">
      <div className="flex items-start gap-3">
        <BellRing size={20} className="mt-0.5 shrink-0 text-primary-600" />
        <div className="min-w-0 flex-1">
          <p className="text-sm font-semibold text-text-primary">
            알림을 켜 두세요
          </p>
          <p className="mt-0.5 text-xs leading-snug text-text-secondary">
            새 활동 등록, 신청 결과, 마감 임박 소식을 놓치지 않고 받을 수
            있습니다.
          </p>
          {push.enable.error && (
            <p className="mt-2 text-xs text-status-error-text">
              {push.enable.error.message}
            </p>
          )}
          <div className="mt-3 flex gap-2">
            <button
              type="button"
              disabled={push.enable.isPending}
              onClick={() => push.enable.mutate()}
              className="min-h-11 flex-1 rounded-lg bg-action-default px-4 text-sm font-semibold text-white hover:bg-action-hover disabled:opacity-60 md:flex-none"
            >
              {push.enable.isPending ? "처리 중" : "알림 켜기"}
            </button>
            <button
              type="button"
              onClick={handleSnooze}
              className="min-h-11 rounded-lg px-4 text-sm font-medium text-text-secondary hover:bg-primary-100"
            >
              나중에
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
