import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import "./global.css";
import App from "./App.jsx";
import ErrorBoundary from "./components/ErrorBoundary.jsx";
import { Analytics } from "@vercel/analytics/react";
import * as Sentry from "@sentry/react";

// 운영 에러 수집. VITE_SENTRY_DSN이 설정된 배포에서만 켜진다.
if (import.meta.env.PROD && import.meta.env.VITE_SENTRY_DSN) {
  Sentry.init({ dsn: import.meta.env.VITE_SENTRY_DSN });
}

// 개발 서버는 서비스워커 없이 돈다. 예전에 등록된 것이 남아 있으면 옛 화면을 계속 보여 주므로 지운다.
if (import.meta.env.DEV && import.meta.env.VITE_DEV_SW !== "true") {
  navigator.serviceWorker
    ?.getRegistrations()
    .then((registrations) => registrations.forEach((r) => r.unregister()));
}

const queryClient = new QueryClient({
  defaultOptions: {
    queries: {
      staleTime: 60 * 1000,
      gcTime: 5 * 60 * 1000,
      retry: 1,
      refetchOnWindowFocus: false,
    },
  },
});

createRoot(document.getElementById("root")).render(
  <StrictMode>
    <QueryClientProvider client={queryClient}>
      <ErrorBoundary>
        <App />
      </ErrorBoundary>
    </QueryClientProvider>
    <Analytics />
  </StrictMode>
);
