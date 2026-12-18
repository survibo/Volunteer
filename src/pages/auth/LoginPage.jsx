import { useState } from "react";
import { useSearchParams } from "react-router";
import { signInWithOAuth } from "../../lib/auth";
import { supabase } from "../../lib/supabase";

// 로컬 Docker DB 전용 로그인(npm run dev:local). 운영 빌드에는 포함되지 않는다.
const DEV_LOGIN =
  import.meta.env.DEV && import.meta.env.VITE_DEV_LOGIN === "true";
const DEV_ACCOUNTS = [
  { label: "관리자", email: "admin@local.test" },
  { label: "정회원", email: "member@local.test" },
  { label: "대기회원", email: "pending@local.test" },
];

export default function LoginPage() {
  const [errorMessage, setErrorMessage] = useState("");
  const [loadingProvider, setLoadingProvider] = useState("");
  const [searchParams] = useSearchParams();

  async function signIn(provider) {
    setErrorMessage("");
    setLoadingProvider(provider);

    try {
      const redirect = searchParams.get("redirect") || "";
      await signInWithOAuth(provider, redirect);
    } catch (error) {
      setErrorMessage(error.message);
      setLoadingProvider("");
    }
  }

  async function devSignIn(email) {
    const { error } = await supabase.auth.signInWithPassword({
      email,
      password: "password",
    });
    if (error) {
      setErrorMessage(error.message);
      return;
    }
    const redirect = searchParams.get("redirect") || "/";
    window.location.assign(/^\/(?!\/)/.test(redirect) ? redirect : "/");
  }

  return (
    <main className="flex min-h-full flex-col overflow-y-auto px-4 py-8 md:p-6">
      <section className="m-auto w-full max-w-[440px] rounded-xl border border-border-default bg-surface-base p-6 md:p-8">
        <p className="mt-1 text-sm text-text-secondary">
          대한스포츠아티스트재활협회
        </p>
        <h1 className="text-4xl font-bold leading-tight text-text-primary md:text-6xl">
          K-SPARA
        </h1>

        <div className="mt-6 flex flex-wrap gap-2.5">
          <button
            className="min-h-[44px] w-full cursor-pointer rounded-xl bg-action-default px-5 font-semibold text-white hover:bg-action-hover disabled:cursor-progress disabled:opacity-65 md:w-auto"
            disabled={loadingProvider !== ""}
            type="button"
            onClick={() => signIn("google")}
          >
            {loadingProvider === "google"
              ? "Google 연결 중"
              : "Google로 로그인"}
          </button>
        </div>
        {DEV_LOGIN && (
          <div className="mt-4 flex flex-wrap gap-2.5 border-t border-border-default pt-4">
            {DEV_ACCOUNTS.map((account) => (
              <button
                key={account.email}
                className="min-h-[44px] cursor-pointer rounded-xl border border-border-default px-4 text-sm font-semibold text-text-primary"
                type="button"
                onClick={() => devSignIn(account.email)}
              >
                로컬 {account.label} 로그인
              </button>
            ))}
          </div>
        )}
        {errorMessage && (
          <p className="mt-3.5 text-sm leading-normal text-status-error-text">
            {errorMessage}
          </p>
        )}
      </section>
    </main>
  );
}
