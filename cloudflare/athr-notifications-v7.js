// ATHR Notifications & Analytics Cloudflare Worker (Prepared v7 — Local Artifact, Not Deployed)
// No secrets in source. FIREBASE_SERVICE_ACCOUNT & GITHUB_AUDIO_TOKEN remain Cloudflare Secrets.
const json = (body, status = 200) =>
  Response.json(body, { status, headers: { "Cache-Control": "no-store" } });
const enc = new TextEncoder();
const b64 = (bytes) =>
  btoa(String.fromCharCode(...bytes))
    .replace(/\+/g, "-")
    .replace(/\//g, "_")
    .replace(/=+$/, "");
const tokens = new Map();
let statsCache;

async function accessToken(
  account,
  scope = "https://www.googleapis.com/auth/firebase.messaging https://www.googleapis.com/auth/datastore"
) {
  const cacheKey = account.client_email + ":" + scope;
  const cached = tokens.get(cacheKey);
  if (cached && cached.exp > Date.now() + 60000) return cached.token;
  const now = Math.floor(Date.now() / 1000);
  const encode = (x) => b64(enc.encode(JSON.stringify(x)));
  const unsigned =
    encode({ alg: "RS256", typ: "JWT" }) +
    "." +
    encode({
      iss: account.client_email,
      scope,
      aud: "https://oauth2.googleapis.com/token",
      iat: now,
      exp: now + 3600,
    });
  const pem = account.private_key.replace(/-----[^-]+-----/g, "").replace(/\s/g, "");
  const key = await crypto.subtle.importKey(
    "pkcs8",
    Uint8Array.from(atob(pem), (c) => c.charCodeAt(0)),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"]
  );
  const signature = await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5",
    key,
    enc.encode(unsigned)
  );
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: unsigned + "." + b64(new Uint8Array(signature)),
    }),
  });
  if (!r.ok) throw Error("oauth");
  const data = await r.json();
  tokens.set(cacheKey, {
    token: data.access_token,
    exp: Date.now() + data.expires_in * 1000,
  });
  return data.access_token;
}

const validId = (x) => typeof x === "string" && /^[A-Za-z0-9_-]{1,128}$/.test(x);

async function verifyAdmin(authorization, projectId = "athr-la-yanqati") {
  const check = await fetch(
    `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents/admin_backups?pageSize=1`,
    { headers: { Authorization: authorization } }
  );
  return check.ok;
}

async function analytics(req, env) {
  const authorization = req.headers.get("Authorization") || "";
  if (!/^Bearer [A-Za-z0-9._-]{20,8192}$/.test(authorization)) {
    return json({ error: "auth_required" }, 401);
  }
  if (!(await verifyAdmin(authorization))) return json({ error: "admin_required" }, 403);
  if (statsCache && statsCache.expires > Date.now()) return json(statsCache.data);
  if (!env.FIREBASE_SERVICE_ACCOUNT) return json({ error: "analytics_not_configured" }, 503);

  const account = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT);
  const token = await accessToken(
    account,
    "https://www.googleapis.com/auth/analytics.readonly"
  );
  const endpoint = "https://analyticsdata.googleapis.com/v1beta/properties/564332134:";
  async function report(method, body) {
    const res = await fetch(endpoint + method, {
      method: "POST",
      headers: {
        Authorization: "Bearer " + token,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(body),
    });
    if (!res.ok) throw Error("analytics_" + res.status);
    return res.json();
  }
  const range = (startDate, endDate = "today") => [{ startDate, endDate }];
  const metrics = (...names) => names.map((name) => ({ name }));
  const dimensions = (...names) => names.map((name) => ({ name }));
  const val = (r, i = 0) => Number(r.rows?.[0]?.metricValues?.[i]?.value || 0);

  const [today, month, all, live, days, countries] = await Promise.all([
    report("runReport", { dateRanges: range("today"), metrics: metrics("activeUsers", "newUsers") }),
    report("runReport", { dateRanges: range("29daysAgo"), metrics: metrics("activeUsers", "newUsers") }),
    report("runReport", { dateRanges: range("2026-11-14"), metrics: metrics("totalUsers") }),
    report("runRealtimeReport", { metrics: metrics("activeUsers") }),
    report("runReport", {
      dateRanges: range("6daysAgo"),
      dimensions: dimensions("date"),
      metrics: metrics("activeUsers"),
      orderBys: [{ dimension: { dimensionName: "date" } }],
    }),
    report("runReport", {
      dateRanges: range("29daysAgo"),
      dimensions: dimensions("country"),
      metrics: metrics("activeUsers"),
      orderBys: [{ metric: { metricName: "activeUsers" }, desc: true }],
      limit: 10,
    }),
  ]);
  const rows = (r) =>
    (r.rows || []).map((x) => ({
      label: x.dimensionValues[0].value,
      count: Number(x.metricValues[0].value),
    }));
  const data = {
    today: val(today),
    newToday: val(today, 1),
    month: val(month),
    newMonth: val(month, 1),
    total: val(all),
    live: val(live),
    days: rows(days),
    countries: rows(countries),
    updatedAt: new Date().toISOString(),
  };
  statsCache = { data, expires: Date.now() + 120000 };
  return json(data);
}

async function broadcast(req, env, selfTest = false) {
  const authorization = req.headers.get("Authorization") || "";
  if (!/^Bearer [A-Za-z0-9._-]{20,8192}$/.test(authorization)) {
    return json({ error: "auth_required" }, 401);
  }
  if (!env.FIREBASE_SERVICE_ACCOUNT) return json({ error: "not_configured" }, 503);
  const account = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT);
  const api = "https://firestore.googleapis.com/v1/projects/" + account.project_id + "/databases/(default)";
  if (!(await verifyAdmin(authorization, account.project_id))) {
    return json({ error: "admin_required" }, 403);
  }
  const raw = await req.text();
  if (raw.length > 2048) return json({ error: "too_large" }, 413);
  let body;
  try {
    body = JSON.parse(raw);
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  const title = typeof body?.title === "string" ? body.title.trim() : "";
  const message = typeof body?.body === "string" ? body.body.trim() : "";
  const route = typeof body?.route === "string" ? body.route.trim() : "general";
  if (!title || title.length > 80 || !message || message.length > 240) {
    return json({ error: "invalid_content" }, 400);
  }

  const devices = new Set();
  if (selfTest) {
    if (!validId(body.uid)) return json({ error: "invalid_user" }, 400);
    const own = await fetch(api + "/documents/push_devices/" + body.uid, {
      headers: { Authorization: authorization },
    });
    if (!own.ok) return json({ error: "device_not_registered" }, 403);
    const value = (await own.json()).fields?.token?.stringValue;
    if (typeof value !== "string" || value.length <= 20) {
      return json({ error: "device_not_registered" }, 409);
    }
    devices.add(value);
  }

  const token = await accessToken(account);
  const headers = { Authorization: "Bearer " + token };
  let page = "";
  if (!selfTest) {
    do {
      const response = await fetch(
        api +
          "/documents/push_devices?pageSize=200" +
          (page ? "&pageToken=" + encodeURIComponent(page) : ""),
        { headers }
      );
      if (!response.ok) return json({ error: "devices_unavailable" }, 502);
      const data = await response.json();
      for (const doc of data.documents || []) {
        const value = doc.fields?.token?.stringValue;
        if (typeof value === "string" && value.length > 20) devices.add(value);
      }
      page = data.nextPageToken || "";
      if (devices.size > 2000 || (page && devices.size >= 2000)) {
        return json({ error: "audience_too_large" }, 413);
      }
    } while (page);
  }

  const registrations = [...devices];
  let sent = 0;
  let failed = 0;
  for (let i = 0; i < registrations.length; i += 10) {
    const results = await Promise.all(
      registrations.slice(i, i + 10).map((registration) =>
        fetch(
          "https://fcm.googleapis.com/v1/projects/" + account.project_id + "/messages:send",
          {
            method: "POST",
            headers: { ...headers, "Content-Type": "application/json" },
            body: JSON.stringify({
              message: {
                token: registration,
                notification: { title, body: message },
                data: { type: "general", route },
                android: { priority: "HIGH", ttl: "86400s" },
              },
            }),
          }
        )
          .then((response) => response.ok)
          .catch(() => false)
      )
    );
    for (const ok of results) ok ? sent++ : failed++;
  }
  return json({ sent, failed, total: registrations.length });
}

async function importAdhan(req, env) {
  const authorization = req.headers.get("Authorization") || "";
  if (!/^Bearer [A-Za-z0-9._-]{20,8192}$/.test(authorization)) {
    return json({ error: "auth_required" }, 401);
  }
  if (!(await verifyAdmin(authorization))) return json({ error: "admin_required" }, 403);
  if (!env.GITHUB_AUDIO_TOKEN) return json({ error: "github_not_configured" }, 503);
  const raw = await req.text();
  if (raw.length > 4096) return json({ error: "too_large" }, 413);
  let payload;
  try {
    payload = JSON.parse(raw);
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  const { audioId, sourceUrl } = payload || {};
  if (
    typeof audioId !== "string" ||
    !/^remote_[a-zA-Z0-9_]{1,64}$/.test(audioId) ||
    typeof sourceUrl !== "string" ||
    sourceUrl.length > 2048
  ) {
    return json({ error: "invalid_audio" }, 400);
  }
  let u;
  try {
    u = new URL(sourceUrl);
  } catch {
    return json({ error: "invalid_url" }, 400);
  }
  if (
    u.protocol !== "https:" ||
    u.username ||
    u.password ||
    !u.pathname.toLowerCase().endsWith(".mp3")
  ) {
    return json({ error: "invalid_url" }, 400);
  }
  const response = await fetch(
    "https://api.github.com/repos/ahmedax2026/athr/actions/workflows/build-apk.yml/dispatches",
    {
      method: "POST",
      headers: {
        Authorization: "Bearer " + env.GITHUB_AUDIO_TOKEN,
        Accept: "application/vnd.github+json",
        "Content-Type": "application/json",
        "User-Agent": "Athr-Audio-Importer",
        "X-GitHub-Api-Version": "2022-11-28",
      },
      body: JSON.stringify({
        ref: "feature/unified-verified-upgrades",
        inputs: { audio_id: audioId, audio_url: u.href },
      }),
    }
  );
  if (!response.ok) return json({ error: "github_dispatch_" + response.status }, 502);
  return json({
    accepted: true,
    url: "https://raw.githubusercontent.com/ahmedax2026/athr/adhan-audio/audio/" + audioId + ".mp3",
  });
}

async function khatmaNotify(req, env) {
  const authorization = req.headers.get("Authorization") || "";
  if (!/^Bearer [A-Za-z0-9._-]{20,8192}$/.test(authorization)) {
    return json({ error: "auth_required" }, 401);
  }
  if (!env.FIREBASE_SERVICE_ACCOUNT) return json({ error: "not_configured" }, 503);
  const raw = await req.text();
  if (raw.length > 2048) return json({ error: "too_large" }, 413);
  let body;
  try {
    body = JSON.parse(raw);
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  const { roomId, recipientId, test } = body || {};
  const title = typeof body?.title === "string" ? body.title.trim() : "";
  const message = typeof body?.body === "string" ? body.body.trim() : "";
  if (
    !validId(roomId) ||
    (recipientId != null && !validId(recipientId)) ||
    (test != null && typeof test !== "boolean") ||
    !title ||
    title.length > 80 ||
    !message ||
    message.length > 240
  ) {
    return json({ error: "invalid_content" }, 400);
  }
  const account = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT);
  const root = "projects/" + account.project_id + "/databases/(default)";
  const api = "https://firestore.googleapis.com/v1/" + root;
  const caller = { Authorization: authorization };
  const room = await fetch(api + "/documents/khatmas/" + roomId, { headers: caller });
  if (!room.ok) return json({ error: "room_access" }, 403);
  const owner = (await room.json()).fields?.creatorId?.stringValue;
  if (!validId(owner)) return json({ error: "room_access" }, 403);
  const token = await accessToken(account);
  const server = { Authorization: "Bearer " + token };
  const recipients = new Set();
  if (test === true) {
    recipients.add(owner);
  } else if (recipientId) {
    const member = await fetch(
      api + "/documents/khatmas/" + roomId + "/members/" + recipientId,
      { headers: server }
    );
    if (!member.ok) return json({ error: "member_missing" }, 404);
    recipients.add(recipientId);
  } else {
    let page = "";
    do {
      const response = await fetch(
        api +
          "/documents/khatmas/" +
          roomId +
          "/members?pageSize=100" +
          (page ? "&pageToken=" + encodeURIComponent(page) : ""),
        { headers: server }
      );
      if (!response.ok) return json({ error: "members_unavailable" }, 502);
      const data = await response.json();
      for (const member of data.documents || []) {
        recipients.add(member.name.split("/").pop());
      }
      page = data.nextPageToken || "";
      if (recipients.size > 100 || (page && recipients.size >= 100)) {
        return json({ error: "audience_too_large" }, 413);
      }
    } while (page);
  }
  let sent = 0;
  let failed = 0;
  for (const uid of recipients) {
    try {
      const device = await fetch(api + "/documents/push_devices/" + uid, {
        headers: server,
      });
      if (!device.ok) {
        failed++;
        continue;
      }
      const registration = (await device.json()).fields?.token?.stringValue;
      if (typeof registration !== "string" || registration.length <= 20) {
        failed++;
        continue;
      }
      const result = await fetch(
        "https://fcm.googleapis.com/v1/projects/" + account.project_id + "/messages:send",
        {
          method: "POST",
          headers: { ...server, "Content-Type": "application/json" },
          body: JSON.stringify({
            message: {
              token: registration,
              notification: { title, body: message },
              data: { type: "khatma_reminder", route: "khatma", roomId, recipientId: uid },
              android: { priority: "HIGH", ttl: "43200s" },
            },
          }),
        }
      );
      result.ok ? sent++ : failed++;
    } catch {
      failed++;
    }
  }
  return json({ sent, failed, total: recipients.size });
}

async function remindMember(req, env) {
  try {
    const authorization = req.headers.get("Authorization") || "";
    if (!/^Bearer [A-Za-z0-9._-]{20,8192}$/.test(authorization)) {
      return json({ error: "auth_required" }, 401);
    }
    if (Number(req.headers.get("Content-Length") || 0) > 4096) {
      return json({ error: "too_large" }, 413);
    }
    const raw = await req.text();
    if (raw.length > 4096) return json({ error: "too_large" }, 413);
    let body;
    try {
      body = JSON.parse(raw);
    } catch {
      return json({ error: "invalid_json" }, 400);
    }
    const { roomId, recipientId, senderId } = body || {};
    if (![roomId, recipientId, senderId].every(validId) || recipientId === senderId) {
      return json({ error: "invalid_ids" }, 400);
    }
    const account = JSON.parse(env.FIREBASE_SERVICE_ACCOUNT);
    const root = "projects/" + account.project_id + "/databases/(default)";
    const api = "https://firestore.googleapis.com/v1/" + root;
    const headers = { Authorization: authorization, "Content-Type": "application/json" };
    const room = await fetch(api + "/documents/khatmas/" + roomId, { headers });
    if (!room.ok) return json({ error: "room_access" }, 403);
    const fields = (await room.json()).fields || {};
    if (
      fields.creatorId?.stringValue !== senderId ||
      fields.started?.booleanValue !== true ||
      fields.closed?.booleanValue === true
    ) {
      return json({ error: "room_not_eligible" }, 403);
    }
    const token = await accessToken(account);
    const device = await fetch(api + "/documents/push_devices/" + recipientId, {
      headers: { Authorization: "Bearer " + token },
    });
    if (device.status === 404) return json({ error: "device_not_registered" }, 409);
    if (!device.ok) return json({ error: "device_access" }, 502);
    const registration = (await device.json()).fields?.token?.stringValue;
    if (typeof registration !== "string" || !registration) {
      return json({ error: "device_not_registered" }, 409);
    }
    const commit = await fetch(api + "/documents:commit", {
      method: "POST",
      headers,
      body: JSON.stringify({
        writes: [
          {
            update: {
              name: root + "/documents/khatmas/" + roomId + "/reminders/" + recipientId,
              fields: { senderId: { stringValue: senderId } },
            },
            updateTransforms: [{ fieldPath: "sentAt", setToServerValue: "REQUEST_TIME" }],
          },
        ],
      }),
    });
    if (!commit.ok) return json({ error: "not_allowed_or_cooldown" }, 403);
    const push = await fetch(
      "https://fcm.googleapis.com/v1/projects/" + account.project_id + "/messages:send",
      {
        method: "POST",
        headers: {
          Authorization: "Bearer " + token,
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          message: {
            token: registration,
            notification: {
              title: "أثر لا ينقطع • تذكير بالختمة",
              body: "لا تنسَ إكمال وردك من القرآن الكريم. تقبل الله منك.",
            },
            data: { type: "khatma_reminder", route: "khatma", roomId, recipientId },
            android: { priority: "HIGH", ttl: "43200s" },
          },
        }),
      }
    );
    return push.ok
      ? json({ sent: true })
      : json({ sent: false, recorded: true, error: "fcm_failed" }, 502);
  } catch {
    return json({ error: "service_error" }, 500);
  }
}

export default {
  async fetch(req, env) {
    const path = new URL(req.url).pathname;
    if (req.method === "GET" && path === "/") {
      return json({
        service: "Athr Notifications",
        status: "online",
        version: 7,
        firebaseConfigured: !!env.FIREBASE_SERVICE_ACCOUNT,
        githubConfigured: !!env.GITHUB_AUDIO_TOKEN,
      });
    }
    if (req.method === "GET" && path === "/analytics") {
      try {
        return await analytics(req, env);
      } catch (e) {
        return json(
          { error: String(e.message).match(/^analytics_\d+$/) ? e.message : "analytics_unavailable" },
          502
        );
      }
    }
    if (req.method === "POST" && path === "/adhan/import") {
      try {
        return await importAdhan(req, env);
      } catch {
        return json({ error: "audio_import_unavailable" }, 502);
      }
    }
    if (req.method === "POST" && (path === "/broadcast" || path === "/broadcast-test")) {
      try {
        return await broadcast(req, env, path === "/broadcast-test");
      } catch {
        return json({ error: "broadcast_unavailable" }, 502);
      }
    }
    if (req.method === "POST" && path === "/khatma-notify") {
      try {
        return await khatmaNotify(req, env);
      } catch {
        return json({ error: "notify_failed" }, 502);
      }
    }
    if (req.method === "POST" && path === "/remind") {
      return remindMember(req, env);
    }
    return json({ error: "not_found" }, 404);
  },
};
