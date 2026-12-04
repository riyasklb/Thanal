// Thanal · send-push
// Sends push notifications through Firebase Cloud Messaging (HTTP v1).
//
// Called by the database (pg_net trigger), not by the app. Deployed with
// verify_jwt = false; instead every call must carry the `x-push-secret`
// header, which is checked against the `push_hook_secret` in Supabase Vault
// (through public.push_hook_ok — callable by the service role only).
//
// Body (POST JSON):
//   { kind: "handover", id }              urgent handover note -> care team
//   { kind: "test", userId }              "notifications are working" -> one person
//   { kind: "request", id }               a colleague's request -> that person / role
//   { kind: "request_reply", id }         on it / can't / done -> the sender
//   { kind: "event_task", id, by }        a checklist item given -> that person
//   { kind: "event_in_charge", id, by }   put in charge of an event -> that person
//   { kind: "chat", id }                  a chat message -> the other members
//   { kind: "asset_issue", id }           an urgent problem with a thing -> admins & managers
//   { kind: "asset_fixed", id }           a reported problem fixed -> the person who reported it
//   { kind: "donor_special", id }         a donor arrives on their birthday etc. -> everyone
//
// Lock-screen text never names a resident or their condition or medicine:
// tablets lie on desks. The notification says *that* something needs
// attention; the app (behind the PIN) says *what*. Event notifications name
// the kind of event and its day, not its title (a title can carry a
// resident's name, e.g. a birthday). Chat notifications say who wrote (and
// in which group), never the message itself — staff talk about residents.
//
// Needs the Edge Function secret FIREBASE_SERVICE_ACCOUNT = the whole
// service-account JSON from Firebase → Project settings → Service accounts.

import { createClient } from "npm:@supabase/supabase-js@2";

type Role = "super_admin" | "manager" | "nurse" | "front_office" | "staff";

type Push = {
  title: string;
  body: string;
  data: Record<string, string>; // FCM data values must be strings
  roles?: Role[]; // send to everyone with these roles…
  userIds?: string[]; // …or to these people
  skip?: string | null; // never to this person (the one who wrote it)
  tag?: string; // same tag replaces the banner instead of stacking
};

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { autoRefreshToken: false, persistSession: false } },
);

const CARE_TEAM: Role[] = ["super_admin", "manager", "nurse"];
const EVERYONE: Role[] = ["super_admin", "manager", "nurse", "front_office", "staff"];

/** A day to remember quietly, not to celebrate. */
const SOMBRE = /memorial|remembrance|death|passed|ormma|shraddh|sraddh|chaatham|in memory/i;
const SHIFT: Record<string, string> = {
  morning: "morning",
  evening: "evening",
  night: "night",
};

const REQUEST: Record<string, string> = {
  call_me: "Please call me",
  come_help: "Need a hand",
  cover_duty: "Cover my duty",
  check_resident: "Check on a resident",
  other: "A request",
};
const ROLE: Record<Role, string> = {
  super_admin: "admins",
  manager: "managers",
  nurse: "nurses",
  front_office: "front office",
  staff: "staff",
};
const EVENT_KIND: Record<string, string> = {
  celebration: "celebration",
  festival: "festival",
  medical_camp: "medical camp",
  visit: "visit",
  meeting: "meeting",
  outing: "outing",
  other: "event",
};
const firstName = (n: string) => (n ?? "").trim().split(/\s+/)[0] || "Someone";

/** "Mon, 7 Dec" in India time. */
const day = (iso: string) =>
  new Date(iso).toLocaleDateString("en-IN", {
    timeZone: "Asia/Kolkata",
    weekday: "short",
    day: "numeric",
    month: "short",
  });

/** What colleagues call this person: their chosen name, else first name. */
async function nameOf(userId: unknown): Promise<string> {
  if (!userId) return "Someone";
  const id = String(userId);
  const { data: p } = await admin
    .from("profiles").select("preferred_name").eq("user_id", id).maybeSingle();
  if (p?.preferred_name?.trim()) return p.preferred_name.trim();
  const { data: l } = await admin
    .from("logins").select("display_name").eq("user_id", id).maybeSingle();
  return firstName(l?.display_name ?? "");
}

const clip = (s: string, n = 60) => (s.length > n ? `${s.slice(0, n - 1)}…` : s);

// ------------------------------------------------------------ What to send

async function compose(kind: string, input: Record<string, unknown>): Promise<Push | null> {
  switch (kind) {
    case "handover": {
      const { data: note } = await admin
        .from("handover_notes")
        .select("id, urgent, shift, author, author_name")
        .eq("id", String(input.id))
        .maybeSingle();
      if (!note || !note.urgent) return null;
      const who = note.author_name?.trim() || "Someone";
      return {
        title: "Urgent handover note",
        body: `${who} left an urgent note for the ${SHIFT[note.shift] ?? ""} shift. Tap to read it.`,
        data: { kind: "handover", id: note.id, urgent: "true" },
        roles: CARE_TEAM,
        skip: note.author,
      };
    }
    case "request": {
      const { data: r } = await admin
        .from("team_requests")
        .select("id, from_user, from_name, to_user, to_role, kind, urgent, status")
        .eq("id", Number(input.id))
        .maybeSingle();
      if (!r || r.status !== "open") return null;
      const who = firstName(r.from_name);
      const what = REQUEST[r.kind] ?? "A request";
      const group = r.to_role ? ` — sent to all ${ROLE[r.to_role as Role] ?? "of you"}` : "";
      return {
        title: r.urgent ? `Urgent · ${who} needs you` : `${who} sent you a request`,
        body: `${what}${group}. Tap to answer.`,
        data: { kind: "request", id: String(r.id), urgent: String(r.urgent) },
        roles: r.to_role ? [r.to_role as Role] : undefined,
        userIds: r.to_user ? [r.to_user] : undefined,
        skip: r.from_user,
      };
    }
    case "request_reply": {
      const { data: r } = await admin
        .from("team_requests")
        .select("id, from_user, kind, status, taken_name")
        .eq("id", Number(input.id))
        .maybeSingle();
      if (!r) return null;
      const who = firstName(r.taken_name ?? "Someone");
      const what = (REQUEST[r.kind] ?? "your request").toLowerCase();
      const line = {
        accepted: `${who} is on it`,
        declined: `${who} can’t do it right now`,
        done: `${who} marked it done`,
      }[r.status as string];
      if (!line) return null;
      return {
        title: line,
        body: `Your request: ${what}. Tap to see.`,
        data: { kind: "request", id: String(r.id) },
        userIds: [r.from_user],
      };
    }
    case "event_task": {
      const { data: t } = await admin
        .from("event_tasks")
        .select("id, title, assignee, done_at, house_events(id, kind, starts_at, status)")
        .eq("id", String(input.id))
        .maybeSingle();
      // deno-lint-ignore no-explicit-any
      const e = (t as any)?.house_events;
      if (!t || !t.assignee || t.done_at || !e || e.status !== "planned") return null;
      if (String(input.by ?? "") === t.assignee) return null;
      const who = await nameOf(input.by);
      return {
        title: `${who} gave you a task`,
        body: `“${clip(t.title)}” — for the ${EVENT_KIND[e.kind] ?? "event"} on ${day(e.starts_at)}. Tap to open.`,
        data: { kind: "event", id: e.id, task: t.id },
        userIds: [t.assignee],
        tag: `event-task-${t.id}`,
      };
    }
    case "event_in_charge": {
      const { data: e } = await admin
        .from("house_events")
        .select("id, kind, starts_at, status, in_charge")
        .eq("id", String(input.id))
        .maybeSingle();
      if (!e || !e.in_charge || e.status !== "planned") return null;
      if (String(input.by ?? "") === e.in_charge) return null;
      const who = await nameOf(input.by);
      return {
        title: "You’re in charge of an event",
        body: `${who} put you in charge of the ${EVENT_KIND[e.kind] ?? "event"} on ${day(e.starts_at)}. Tap to see the checklist.`,
        data: { kind: "event", id: e.id },
        userIds: [e.in_charge],
        tag: `event-charge-${e.id}`,
      };
    }
    case "chat": {
      const { data: m } = await admin
        .from("chat_messages")
        .select("id, thread_id, sender, kind, deleted_at, chat_threads(id, is_group, title)")
        .eq("id", String(input.id))
        .maybeSingle();
      // deno-lint-ignore no-explicit-any
      const t = (m as any)?.chat_threads;
      if (!m || !t || m.kind === "system" || m.deleted_at) return null;
      const { data: members } = await admin
        .from("chat_members")
        .select("user_id, muted")
        .eq("thread_id", m.thread_id);
      const to = (members ?? [])
        .filter((x) => !x.muted && x.user_id !== m.sender)
        .map((x) => x.user_id);
      if (to.length === 0) return null;
      const who = await nameOf(m.sender);
      const what = m.kind === "photo" ? "sent a photo" : "sent a message";
      return {
        title: t.is_group ? clip(t.title ?? "Group", 40) : who,
        body: t.is_group
          ? `${who} ${what}. Tap to read.`
          : `${what[0].toUpperCase()}${what.slice(1)}. Tap to read.`,
        data: { kind: "chat", id: String(m.thread_id) },
        userIds: to,
        skip: m.sender,
        // One banner per chat, updated as messages come in.
        tag: `chat-${m.thread_id}`,
      };
    }
    case "asset_issue":
    case "asset_fixed": {
      const { data: i } = await admin
        .from("asset_issues")
        .select("id, asset_id, urgency, status, reported_by, resolved_by, assets(name, room_label, place)")
        .eq("id", String(input.id))
        .maybeSingle();
      // deno-lint-ignore no-explicit-any
      const a = (i as any)?.assets;
      if (!i || !a) return null;
      const where = a.room_label || a.place;
      const thing = clip(a.name ?? "Something", 40);
      if (kind === "asset_issue") {
        if (i.urgency !== "urgent" || i.status !== "open") return null;
        const who = await nameOf(i.reported_by);
        return {
          title: `Urgent repair · ${thing}`,
          body: `${who} reported a problem${where ? ` (${clip(where, 40)})` : ""}. Tap to see it.`,
          data: { kind: "asset", id: String(i.asset_id) },
          roles: ["super_admin", "manager"],
          skip: i.reported_by,
          tag: `asset-${i.asset_id}`,
        };
      }
      if (i.status !== "fixed" || !i.reported_by) return null;
      const by = await nameOf(i.resolved_by);
      return {
        title: `Fixed · ${thing}`,
        body: `${by} marked the problem you reported as fixed.`,
        data: { kind: "asset", id: String(i.asset_id) },
        userIds: [i.reported_by],
        skip: i.resolved_by,
        tag: `asset-${i.asset_id}`,
      };
    }
    case "donor_special": {
      const { data: v } = await admin
        .from("guest_visits")
        .select("id, donor_id, in_person, donors(id, name, organisation)")
        .eq("id", Number(input.id))
        .maybeSingle();
      // deno-lint-ignore no-explicit-any
      const d = (v as any)?.donors;
      if (!v || !d || v.in_person === false) return null;
      const { data: days } = await admin.rpc("donor_special_today", { p_donor: d.id });
      const list = (days ?? []) as { kind: string; title: string; turning?: number | null }[];
      if (list.length === 0) return null;
      const who = clip((d.organisation || d.name || "A donor").trim(), 40);
      const happy = list.filter((o) => !(o.kind === "remember" && SOMBRE.test(o.title)));
      const sombre = list.length > happy.length;
      const first = happy[0];
      let title: string;
      if (!first) {
        title = `🕯️ ${who} is here on a day of remembrance`;
      } else if (first.kind === "birthday") {
        title = `🎂 ${who} is here on their ${first.title}${first.turning ? ` (${first.turning})` : ""}!`;
      } else if (first.kind === "anniversary") {
        title = `💐 ${who} is here on their wedding anniversary${first.turning ? ` (${first.turning} years)` : ""}`;
      } else if (first.kind === "family") {
        title = `🎂 ${who} is here — it’s ${clip(first.title, 40)} today`;
      } else {
        title = `✨ ${who} is here on a special day — ${clip(first.title, 40)}`;
      }
      const also = happy.slice(1).map((o) => o.title);
      const body = [
        first ? "Please wish them when you meet them." : "Please be gentle and kind with them today.",
        also.length ? `Also today: ${also.join(", ")}.` : "",
        first && sombre ? "It is also a day of remembrance for them." : "",
      ].filter(Boolean).join(" ");
      return {
        title,
        body,
        data: { kind: "donor", id: String(d.id) },
        roles: EVERYONE,
        tag: `donor-special-${d.id}`,
      };
    }
    case "test":
      return {
        title: "Thanal notifications are on",
        body: "This tablet will now get urgent alerts for you.",
        data: { kind: "test" },
        userIds: [String(input.userId)],
      };
    default:
      return null;
  }
}

// --------------------------------------------------------------- Who gets it

async function tokensFor(p: Push): Promise<string[]> {
  let users = p.userIds ?? [];
  if (p.roles) {
    const { data, error } = await admin
      .from("logins")
      .select("user_id")
      .in("role", p.roles)
      .eq("active", true);
    if (error) throw error;
    users = data.map((r) => r.user_id);
  } else if (users.length) {
    // Never to a login that has been turned off.
    const { data, error } = await admin
      .from("logins")
      .select("user_id")
      .in("user_id", users)
      .eq("active", true);
    if (error) throw error;
    users = data.map((r) => r.user_id);
  }
  users = users.filter((u) => u && u !== p.skip);
  if (users.length === 0) return [];
  const { data, error } = await admin
    .from("push_tokens")
    .select("token")
    .in("user_id", users);
  if (error) throw error;
  return data.map((r) => r.token);
}

// ----------------------------------------------------------- Google sign-in

type ServiceAccount = { project_id: string; client_email: string; private_key: string };
let cached: { token: string; until: number } | null = null;

function b64url(bytes: Uint8Array): string {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

/** A short-lived Google access token, signed with the service-account key. */
async function googleToken(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cached && cached.until > now + 60) return cached.token;

  const enc = (o: unknown) => b64url(new TextEncoder().encode(JSON.stringify(o)));
  const unsigned = `${enc({ alg: "RS256", typ: "JWT" })}.${enc({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })}`;
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey(
    "pkcs8",
    der,
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned)),
  );

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: `${unsigned}.${b64url(sig)}`,
    }),
  });
  const json = await res.json();
  if (!res.ok) throw new Error(`Google sign-in failed: ${JSON.stringify(json)}`);
  cached = { token: json.access_token, until: now + (json.expires_in ?? 3600) };
  return cached.token;
}

// ------------------------------------------------------------------ Sending

async function send(p: Push, tokens: string[]) {
  const raw = Deno.env.get("FIREBASE_SERVICE_ACCOUNT");
  if (!raw) throw new Error("FIREBASE_SERVICE_ACCOUNT secret is not set");
  const sa = JSON.parse(raw) as ServiceAccount;
  const access = await googleToken(sa);
  const url = `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`;

  let sent = 0;
  const dead: string[] = [];
  const errors: string[] = [];
  await Promise.all(tokens.map(async (token) => {
    const res = await fetch(url, {
      method: "POST",
      headers: { authorization: `Bearer ${access}`, "content-type": "application/json" },
      body: JSON.stringify({
        message: {
          // A Firebase Installation ID or an older registration token —
          // during the transition the `token` field accepts both.
          token,
          notification: { title: p.title, body: p.body },
          data: p.data,
          android: {
            priority: "HIGH",
            notification: {
              channel_id: "thanal_alerts", // created in MainActivity.kt
              // Same note twice replaces the banner instead of stacking.
              tag: p.tag ?? `${p.data.kind}-${p.data.id ?? ""}`,
            },
          },
        },
      }),
    });
    if (res.ok) {
      sent++;
      return;
    }
    const text = await res.text();
    // App uninstalled, data cleared, or a token from another Firebase project.
    if (
      res.status === 404 || text.includes("UNREGISTERED") ||
      text.includes("NOT_FOUND") || text.includes("SENDER_ID_MISMATCH")
    ) {
      dead.push(token);
    } else {
      errors.push(`${res.status} ${text.slice(0, 200)}`);
    }
  }));

  if (dead.length) await admin.from("push_tokens").delete().in("token", dead);
  return { sent, removed: dead.length, errors };
}

// ------------------------------------------------------------------- Server

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("POST only", { status: 405 });

  const secret = req.headers.get("x-push-secret") ?? "";
  const { data: ok } = await admin.rpc("push_hook_ok", { p_secret: secret });
  if (ok !== true) return new Response("Not allowed", { status: 401 });

  try {
    const input = await req.json() as Record<string, unknown>;
    const push = await compose(String(input.kind ?? ""), input);
    if (!push) return Response.json({ sent: 0, skipped: true });
    const tokens = await tokensFor(push);
    if (tokens.length === 0) return Response.json({ sent: 0, noDevices: true });
    const result = await send(push, tokens);
    if (result.errors.length) console.error("send-push errors", result.errors);
    return Response.json(result);
  } catch (e) {
    console.error("send-push failed", e);
    return Response.json({ error: String(e) }, { status: 500 });
  }
});
