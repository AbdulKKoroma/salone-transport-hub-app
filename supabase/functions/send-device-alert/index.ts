import { JWT } from "npm:google-auth-library@11.4.1";
import { timingSafeEqual } from "node:crypto";
import { boundedBody } from "../_shared/request.mjs";
import { serverDatabase } from "../_shared/database.ts";
Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response(null, { status: 405 });
  const secret = Deno.env.get("ALERT_HOOK_SECRET") ?? "";
  const given = new TextEncoder().encode(
    req.headers.get("x-salone-hook") ?? "",
  );
  const expected = new TextEncoder().encode(secret);
  if (
    expected.length < 32 || given.length !== expected.length ||
    !timingSafeEqual(expected, given)
  ) return new Response(null, { status: 403 });
  let stage = "decode_webhook";
  let notificationId: number | undefined;
  try {
    const event = JSON.parse(
      new TextDecoder().decode(await boundedBody(req, 16384)),
    );
    const id = event.record?.notification_id;
    if (
      event.schema !== "public" || event.table !== "notifications" ||
      event.type !== "INSERT" || !Number.isSafeInteger(id) || id < 1
    ) return new Response(null, { status: 400 });
    notificationId = id;
    stage = "lookup_devices";
    const db = serverDatabase(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    const targets = await db.rpc("device_alert_targets", { event_id: id }) as {
      token: string;
      owner_id: string;
    }[];
    if (!targets.length) {
      console.info(
        JSON.stringify({ event: "push_no_targets", notificationId }),
      );
    }
    if (targets.length) {
      stage = "read_firebase_secret";
      const config = JSON.parse(Deno.env.get("FCM_SERVICE_ACCOUNT")!);
      if (!/^[a-z0-9-]+$/.test(config.project_id)) throw Error();
      if (
        typeof config.client_email !== "string" ||
        !config.private_key?.includes("BEGIN PRIVATE KEY")
      ) throw Error();
      stage = "google_access_token";
      const oauth = new JWT({
        email: config.client_email,
        key: config.private_key,
        scopes: ["https://www.googleapis.com/auth/firebase.messaging"],
      });
      const access = await oauth.getAccessToken();
      if (!access.token) throw Error();
      stage = "firebase_send";
      await Promise.all(targets.map(async (target) => {
        const res = await fetch(
          "https://fcm.googleapis.com/v1/projects/" + config.project_id +
            "/messages:send",
          {
            method: "POST",
            redirect: "error",
            signal: AbortSignal.timeout(10000),
            headers: {
              Authorization: "Bearer " + access.token,
              "Content-Type": "application/json",
            },
            body: JSON.stringify({
              message: {
                token: target.token,
                data: { event: String(id), owner: target.owner_id },
                android: { priority: "high", ttl: "300s" },
              },
            }),
          },
        );
        if (!res.ok) {
          const payload = await res.json().catch(() => null);
          const details = payload?.error?.details;
          const code = Array.isArray(details)
            ? details.find((item) =>
              item?.["@type"] ===
                "type.googleapis.com/google.firebase.fcm.v1.FcmError"
            )?.errorCode
            : undefined;
          const known = [
            "UNREGISTERED",
            "SENDER_ID_MISMATCH",
            "INVALID_ARGUMENT",
            "QUOTA_EXCEEDED",
            "UNAVAILABLE",
            "INTERNAL",
            "THIRD_PARTY_AUTH_ERROR",
          ];
          console.warn(
            JSON.stringify({
              event: "push_firebase_rejected",
              notificationId,
              httpStatus: res.status,
              code: known.includes(code) ? code : "OTHER",
            }),
          );
          if (res.status !== 404) throw Error();
        } else {
          console.info(
            JSON.stringify({ event: "push_firebase_accepted", notificationId }),
          );
        }
      }));
    }
    return new Response(null, { status: 204 });
  } catch {
    console.error(
      JSON.stringify({ event: "push_failed", stage, notificationId }),
    );
    return new Response(null, { status: 503 });
  }
});
