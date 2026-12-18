import { useRef, useState } from "react";
import { BellRing, CircleCheck } from "lucide-react";
import { useActivityPushStatus, useSendActivityPush } from "../hooks/useActivities";
import { formatDateTime } from "../lib/dateUtils";

const DAY_MS = 24 * 60 * 60 * 1000;
const MAX_MESSAGE_LENGTH = 200;

const audiences = [
  {
    value: "not_applied",
    label: "아직 신청하지 않은 회원",
    defaultMessage: "아직 신청을 받고 있습니다. 확인해 보세요.",
  },
  {
    value: "accepted",
    label: "참가 확정된 회원",
    defaultMessage: "참가 안내를 확인해 주세요.",
  },
  {
    value: "all",
    label: "전체 회원",
    defaultMessage: "새 소식이 있습니다. 확인해 주세요.",
  },
];

const audienceLabel = Object.fromEntries(audiences.map((a) => [a.value, a.label]));

function errorText(error) {
  if (error?.message === "push_cooldown") {
    return "방금 이 게시물의 알림이 발송되었습니다. 10분 뒤에 다시 보낼 수 있습니다.";
  }
  if (error?.message === "no_recipients") {
    return "받을 회원이 없습니다.";
  }
  return "알림을 보내지 못했습니다. 잠시 뒤 다시 시도해 주세요.";
}

export default function ActivityPushButton({ kind, activity }) {
  const [open, setOpen] = useState(false);

  return (
    <>
      <button
        className="inline-flex min-h-[38px] cursor-pointer items-center justify-center gap-2 rounded-lg border border-border-default bg-white px-4 text-sm font-medium text-text-primary hover:bg-surface-subtle"
        type="button"
        onClick={() => setOpen(true)}
      >
        <BellRing size={16} />
        알림 보내기
      </button>
      {open && (
        <ActivityPushModal
          kind={kind}
          activity={activity}
          onClose={() => setOpen(false)}
        />
      )}
    </>
  );
}

function ActivityPushModal({ kind, activity, onClose }) {
  const [openedAt] = useState(() => Date.now());
  const deadlinePassed =
    new Date(activity.application_deadline).getTime() <= openedAt;
  const [audience, setAudience] = useState(
    deadlinePassed ? "accepted" : "not_applied"
  );
  const [customMessage, setCustomMessage] = useState(null);
  const [resendConfirmed, setResendConfirmed] = useState(false);

  const { data: status, isLoading, isError } = useActivityPushStatus(
    kind,
    activity.id
  );
  const sendMutation = useSendActivityPush(kind, activity.id);
  // 버튼이 비활성으로 바뀌기 전에 들어온 두 번째 클릭을 무시한다.
  const sendingRef = useRef(false);

  const selected = audiences.find((a) => a.value === audience);
  const message = customMessage ?? selected.defaultMessage;
  const counts = status?.audiences?.[audience] ?? { total: 0, push: 0 };
  const lastSend = status?.last_send ?? null;
  const waitMinutes = Math.ceil((status?.wait_seconds ?? 0) / 60);
  const sentRecently =
    lastSend && openedAt - new Date(lastSend.sent_at).getTime() < DAY_MS;
  const needsResendConfirm = sentRecently && waitMinutes === 0;

  const canSend =
    !!status &&
    waitMinutes === 0 &&
    counts.total > 0 &&
    message.trim().length > 0 &&
    (!needsResendConfirm || resendConfirmed) &&
    !sendMutation.isPending;

  function send() {
    if (sendingRef.current) return;
    sendingRef.current = true;
    sendMutation.mutate(
      { audience, message: message.trim() },
      {
        onError: () => {
          sendingRef.current = false;
        },
      }
    );
  }

  function close() {
    if (!sendMutation.isPending) onClose();
  }

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-black/40 sm:items-center sm:p-4"
      onClick={close}
    >
      <div
        className="max-h-[92dvh] w-full overflow-y-auto rounded-t-2xl bg-surface-base p-5 pb-[max(1.25rem,env(safe-area-inset-bottom))] shadow-lg sm:max-w-md sm:rounded-xl sm:p-6"
        role="dialog"
        aria-modal="true"
        aria-label="알림 보내기"
        onClick={(e) => e.stopPropagation()}
      >
        {sendMutation.isSuccess ? (
          <div className="grid justify-items-center gap-3 py-4 text-center">
            <CircleCheck className="text-emerald-600" size={40} />
            <h2 className="text-lg font-bold text-text-primary">
              {sendMutation.data}명에게 알림을 보냈습니다
            </h2>
            <p className="text-sm text-text-secondary">
              같은 게시물의 알림은 10분 뒤에 다시 보낼 수 있습니다.
            </p>
            <button
              className="mt-2 inline-flex min-h-[44px] w-full cursor-pointer items-center justify-center rounded-xl bg-action-default px-5 font-semibold text-white hover:bg-action-hover"
              type="button"
              onClick={onClose}
            >
              확인
            </button>
          </div>
        ) : (
          <div className="grid gap-5">
            <div>
              <h2 className="text-lg font-bold text-text-primary">알림 보내기</h2>
              <p className="mt-1 text-sm text-text-secondary">
                앱 알림함에 표시되고, 푸시를 켠 회원은 휴대폰 알림도 받습니다.
              </p>
            </div>

            {isLoading && (
              <p className="text-sm text-text-secondary">불러오는 중…</p>
            )}
            {isError && (
              <p className="text-sm text-status-error-text">
                발송 정보를 불러오지 못했습니다. 닫고 다시 열어 주세요.
              </p>
            )}

            {status && (
              <>
                <div className="rounded-lg bg-surface-subtle px-3.5 py-3 text-sm">
                  {lastSend ? (
                    <>
                      <p className="font-semibold text-text-primary">
                        마지막 발송 {formatDateTime(lastSend.sent_at)}
                      </p>
                      <p className="mt-0.5 text-text-secondary">
                        {audienceLabel[lastSend.audience]} {lastSend.recipient_count}명
                        {lastSend.sender_name ? ` · ${lastSend.sender_name}` : ""}
                      </p>
                      <p className="mt-1 break-words text-text-secondary">
                        “{lastSend.message}”
                      </p>
                    </>
                  ) : (
                    <p className="text-text-secondary">
                      아직 직접 보낸 알림이 없습니다. 게시물을 등록할 때 새 글
                      알림은 자동으로 한 번 나갔습니다.
                    </p>
                  )}
                </div>

                <fieldset className="grid gap-2">
                  <legend className="mb-2 text-xs font-semibold text-text-secondary">
                    받는 사람
                  </legend>
                  {audiences.map((option) => {
                    const c = status.audiences?.[option.value] ?? { total: 0, push: 0 };
                    const checked = audience === option.value;
                    return (
                      <label
                        key={option.value}
                        className={`flex min-h-[48px] items-center gap-3 rounded-lg border px-3.5 py-2 ${
                          checked
                            ? "border-action-default bg-primary-50"
                            : "border-border-default bg-white"
                        } ${c.total === 0 ? "opacity-50" : "cursor-pointer"}`}
                      >
                        <input
                          type="radio"
                          name="push-audience"
                          checked={checked}
                          disabled={c.total === 0}
                          onChange={() => {
                            setAudience(option.value);
                            setResendConfirmed(false);
                          }}
                        />
                        <span className="flex-1 text-sm font-medium text-text-primary">
                          {option.label}
                        </span>
                        <span className="text-right text-xs text-text-secondary">
                          <span className="block text-sm font-semibold text-text-primary">
                            {c.total}명
                          </span>
                          푸시 {c.push}명
                        </span>
                      </label>
                    );
                  })}
                </fieldset>

                <label className="grid gap-2 text-xs font-semibold text-text-secondary">
                  내용
                  <textarea
                    className="min-h-20 w-full resize-y rounded-lg border border-border-default bg-white px-3 py-2 text-sm font-normal text-text-primary"
                    maxLength={MAX_MESSAGE_LENGTH}
                    value={message}
                    onChange={(e) => setCustomMessage(e.target.value)}
                  />
                  <span className="text-right font-normal">
                    {message.length}/{MAX_MESSAGE_LENGTH}
                  </span>
                </label>

                <div className="grid gap-1.5">
                  <p className="text-xs font-semibold text-text-secondary">미리보기</p>
                  <div className="rounded-lg border border-border-default px-3.5 py-3">
                    <p className="break-words text-sm font-semibold text-text-primary">
                      {activity.title}
                    </p>
                    <p className="mt-0.5 whitespace-pre-wrap break-words text-sm text-text-secondary">
                      {message.trim() || "내용을 입력해 주세요."}
                    </p>
                  </div>
                </div>

                {waitMinutes > 0 && (
                  <p className="rounded-lg border border-amber-200 bg-amber-50 px-3.5 py-3 text-sm text-amber-800">
                    방금 알림을 보냈습니다. {waitMinutes}분 뒤에 다시 보낼 수
                    있습니다.
                  </p>
                )}
                {needsResendConfirm && (
                  <label className="flex cursor-pointer items-start gap-2.5 rounded-lg border border-amber-200 bg-amber-50 px-3.5 py-3 text-sm text-amber-800">
                    <input
                      className="mt-0.5"
                      type="checkbox"
                      checked={resendConfirmed}
                      onChange={(e) => setResendConfirmed(e.target.checked)}
                    />
                    <span>
                      최근 24시간 안에 이미 알림을 보냈습니다. 그래도 다시
                      보냅니다.
                    </span>
                  </label>
                )}
              </>
            )}

            {sendMutation.isError && (
              <p className="text-sm text-status-error-text">
                {errorText(sendMutation.error)}
              </p>
            )}

            <div className="flex gap-2.5">
              <button
                className="inline-flex min-h-[44px] flex-1 cursor-pointer items-center justify-center rounded-xl border border-border-default bg-white px-5 font-medium text-text-primary hover:bg-surface-subtle"
                type="button"
                onClick={close}
              >
                닫기
              </button>
              <button
                className="inline-flex min-h-[44px] flex-[2] cursor-pointer items-center justify-center rounded-xl bg-action-default px-5 font-semibold text-white hover:bg-action-hover disabled:cursor-not-allowed disabled:opacity-50"
                disabled={!canSend}
                type="button"
                onClick={send}
              >
                {sendMutation.isPending
                  ? "보내는 중"
                  : counts.total > 0
                    ? `${counts.total}명에게 보내기`
                    : "보내기"}
              </button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
