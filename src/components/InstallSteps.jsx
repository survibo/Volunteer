import { EllipsisVertical, Share, SquarePlus } from "lucide-react";
import { getInstallPlatform } from "../lib/installPrompt";

// 설치 버튼을 띄울 수 없는 브라우저(아이폰 등)를 위한 단계별 안내.
export default function InstallSteps() {
  const platform = getInstallPlatform();
  const iconClass = "mx-0.5 inline-block align-text-bottom text-action-default";

  const steps =
    platform === "android"
      ? [
          <>
            브라우저 메뉴 <EllipsisVertical size={16} className={iconClass} />를
            엽니다.
          </>,
          <>
            <strong>홈 화면에 추가</strong> 또는 <strong>앱 설치</strong>를
            누릅니다.
          </>,
        ]
      : [
          <>
            {platform === "ios-other" ? "주소창 옆" : "화면 아래"} 공유 버튼{" "}
            <Share size={16} className={iconClass} />을 누릅니다.
          </>,
          <>
            목록을 내려 <strong>홈 화면에 추가</strong>{" "}
            <SquarePlus size={16} className={iconClass} />를 누릅니다.
          </>,
          <>
            오른쪽 위 <strong>추가</strong>를 누르면 끝납니다.
          </>,
        ];

  return (
    <ol className="grid gap-2">
      {steps.map((step, index) => (
        <li key={index} className="flex gap-2.5 text-sm text-text-primary">
          <span className="flex h-5 w-5 shrink-0 items-center justify-center rounded-full bg-primary-100 text-[11px] font-bold text-primary-700">
            {index + 1}
          </span>
          <span className="min-w-0 leading-snug">{step}</span>
        </li>
      ))}
    </ol>
  );
}
