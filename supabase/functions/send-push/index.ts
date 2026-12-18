import { createClient } from "npm:@supabase/supabase-js@2";
import webpush from "npm:web-push@3.6.7";

type NotificationRecord = {
  id: string;
  user_id: string;
  type: string;
  title: string;
  body: string | null;
  data: Record<string, unknown> | null;
};

type DeviceToken = {
  id: string;
  user_id: string;
  endpoint: string | null;
  token: unknown;
};

const supabaseUrl = Deno.env.get("SUPABASE_URL");
const serviceRoleKey = getServiceRoleKey();

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return json({ error: "Method not allowed" }, 405);
  }

  if (!supabaseUrl || !serviceRoleKey) {
    return json({ error: "Missing Supabase runtime secrets" }, 500);
  }

  const supabase = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false },
  });

  // DB 트리거(invoke_send_push)만 호출할 수 있도록 공유 비밀을 확인한다.
  // 헤더가 없는 요청은 DB를 조회하기 전에 거절한다.
  const secret = req.headers.get("x-push-secret");
  if (!secret) {
    return json({ error: "Unauthorized" }, 401);
  }

  const config = await getPushConfig(supabase);
  if (!config.send_push_secret || secret !== config.send_push_secret) {
    return json({ error: "Unauthorized" }, 401);
  }

  if (!config.vapid_public_key || !config.vapid_private_key) {
    return json({ error: "Missing VAPID config" }, 500);
  }
  webpush.setVapidDetails(
    config.vapid_subject ?? "mailto:admin@example.com",
    config.vapid_public_key,
    config.vapid_private_key
  );

  // DB 트리거가 한 번의 INSERT에서 만들어진 알림을 묶어서 보낸다.
  const payload = await req.json().catch(() => null);
  const notifications: NotificationRecord[] = Array.isArray(
    payload?.notifications
  )
    ? payload.notifications.filter(
        (n: NotificationRecord | null) => n?.id && n?.user_id && n?.title
      )
    : [];

  if (notifications.length === 0) {
    return json({ error: "Invalid notification payload" }, 400);
  }

  const userIds = [...new Set(notifications.map((n) => n.user_id))];

  const { data: tokens, error } = await supabase
    .from("device_tokens")
    .select("id, user_id, endpoint, token")
    .in("user_id", userIds)
    .eq("platform", "web");

  if (error) {
    console.error("device token lookup failed", error);
    return json({ error: "Device token lookup failed" }, 500);
  }

  const tokensByUser = new Map<string, DeviceToken[]>();
  for (const row of (tokens ?? []) as DeviceToken[]) {
    const list = tokensByUser.get(row.user_id) ?? [];
    list.push(row);
    tokensByUser.set(row.user_id, list);
  }

  let sent = 0;
  let failed = 0;
  const expiredTokenIds = new Set<string>();

  await Promise.all(
    notifications.flatMap((notification) => {
      const body = JSON.stringify({
        title: notification.title,
        body: notification.body ?? "",
        notification_id: notification.id,
        url: getNotificationLink(notification) ?? "/",
      });

      return (tokensByUser.get(notification.user_id) ?? []).map(async (row) => {
        const subscription = parseSubscription(row);
        if (!subscription) {
          failed += 1;
          return;
        }

        try {
          await webpush.sendNotification(subscription, body, {
            TTL: 60 * 60 * 24,
            urgency: "high",
          });
          sent += 1;
        } catch (err) {
          const statusCode = getStatusCode(err);
          if (statusCode === 404 || statusCode === 410) {
            expiredTokenIds.add(row.id);
            return;
          }

          failed += 1;
          console.error("push send failed", statusCode, err);
        }
      });
    })
  );

  let removed = 0;
  if (expiredTokenIds.size > 0) {
    const { error: deleteError } = await supabase
      .from("device_tokens")
      .delete()
      .in("id", [...expiredTokenIds]);

    if (deleteError) {
      console.error("expired token cleanup failed", deleteError);
    } else {
      removed = expiredTokenIds.size;
    }
  }

  const result = { notifications: notifications.length, sent, removed, failed };
  console.log("push result", JSON.stringify(result));
  return json(result);
});

function parseSubscription(row: DeviceToken) {
  if (!row.token) return null;

  let subscription: Record<string, unknown>;

  try {
    subscription =
      typeof row.token === "string"
        ? JSON.parse(row.token)
        : (row.token as Record<string, unknown>);
  } catch {
    return null;
  }

  if (!subscription.endpoint && row.endpoint) {
    subscription.endpoint = row.endpoint;
  }

  return subscription;
}

function getNotificationLink(notification: NotificationRecord) {
  const data = notification.data ?? {};
  const kind =
    data.kind === "education" || data.activity_type === "education"
      ? "education"
      : "volunteer";
  const activityId =
    typeof data.activity_id === "string" ? data.activity_id : null;
  const userId = typeof data.user_id === "string" ? data.user_id : null;
  const activityBase = kind === "education" ? "/education" : "/volunteer";

  switch (notification.type) {
    case "new_activity":
    case "activity_reminder":
    case "activity_cancelled":
    case "activity_updated":
    case "deadline_approaching":
      return activityId ? `${activityBase}/${activityId}` : activityBase;
    case "application_accepted":
    case "application_rejected":
    case "application_status":
    case "application_received":
      return kind === "education"
        ? "/mylist?tab=education"
        : "/mylist?tab=volunteer";
    case "member_approved":
      return "/mypage";
    case "new_member_registered":
      return userId ? `/admin/members/${userId}` : "/admin";
    case "activity_capacity_full":
      if (!activityId) return "/admin";
      return kind === "education"
        ? `/admin/education/${activityId}/applications`
        : `/admin/volunteer/${activityId}/applications`;
    case "new_admin_granted":
      return "/admin";
    default:
      return null;
  }
}

function getStatusCode(err: unknown) {
  if (typeof err === "object" && err && "statusCode" in err) {
    return Number((err as { statusCode?: number }).statusCode);
  }
  return null;
}

function getServiceRoleKey() {
  const legacyKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (legacyKey) return legacyKey;

  try {
    const secretKeys = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}");
    return secretKeys.service_role ?? secretKeys.serviceRole ?? null;
  } catch {
    return null;
  }
}

async function getPushConfig(supabase: ReturnType<typeof createClient>) {
  const { data, error } = await supabase
    .from("push_config")
    .select("key, value")
    .in("key", [
      "vapid_public_key",
      "vapid_private_key",
      "vapid_subject",
      "send_push_secret",
    ]);

  if (error) throw error;

  return Object.fromEntries(
    (data ?? []).map((row) => [row.key, row.value])
  ) as {
    vapid_public_key?: string;
    vapid_private_key?: string;
    vapid_subject?: string;
    send_push_secret?: string;
  };
}

function json(data: unknown, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}
