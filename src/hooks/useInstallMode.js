import { useSyncExternalStore } from "react";
import { getInstallMode, subscribeInstall } from "../lib/installPrompt";

export function useInstallMode() {
  return useSyncExternalStore(subscribeInstall, getInstallMode);
}
