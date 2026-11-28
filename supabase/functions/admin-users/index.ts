// Thanal · admin-users
// Creates logins, resets PINs, changes roles and turns logins on/off.
// The app never writes `logins` directly — it calls this function, which
// checks the caller's role and then acts with the service role.
//
// Actions (POST JSON { action, ... }):
//   create      { phone, name, role, staffId? }      -> { userId, code }
//   reset_pin   { userId }                           -> { code }
//   set_role    { userId, role }                     -> { ok }
//   set_active  { userId, active }                   -> { ok }
//
// The first Super Admin was created once in the database (28 Nov 2026),
// so there is no open "bootstrap" door here.
//
// A "code" is a one-time 6-digit number. The admin tells the person; they
// sign in with it once and then choose their own PIN. No SMS needed.

import { createClient } from "npm:@supabase/supabase-js@2";

type Role = "super_admin" | "manager" | "nurse" | "front_office" | "staff";

const ROLES: Role[] = ["super_admin", "manager", "nurse", "front_office", "staff"];

// Who may hand out which role.
const CAN_GRANT: Record<Role, Role[]> = {
  super_admin: ["super_admin", "manager", "nurse", "front_office", "staff"],
  manager: ["nurse", "front_office", "staff"],
  nurse: [],
  front_office: [],
  staff: [],
};

// How roles read in the activity log.
const LABEL: Record<Role, string> = {
  super_admin: "Super Admin",
  manager: "Manager",
  nurse: "Nurse",
  front_office: "Front office",
  staff: "Staff",
};

const url = Deno.env.get("SUPABASE_URL")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

const admin = createClient(url, serviceKey, {
  auth: { autoRefreshToken: false, persistSession: false },
});

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

class Refused extends Error {
  constructor(message: string, readonly status = 400) {
    super(message);
  }
}

const emailFor = (phone: string) => `${phone}@login.thanal.app`;

function oneTimeCode(): string {
  const n = new Uint32Array(1);
  crypto.getRandomValues(n);
  return String(n[0] % 1_000_000).padStart(6, "0");
}

function checkPhone(phone: unknown): string {
  const p = String(phone ?? "").replace(/\D/g, "");
  if (p.length !== 10) throw new Refused("Mobile number should be 10 digits.");
  return p;
}

function checkRole(role: unknown): Role {
  if (!ROLES.includes(role as Role)) throw new Refused("Unknown role.");
  return role as Role;
}

async function log(
  actor: { id: string; name: string; role: Role } | null,
  action: string,
  detail: string,
) {
  await admin.from("activity_log").insert({
    actor: actor?.id ?? null,
    actor_name: actor?.name ?? "System",
    actor_role: actor?.role ?? null,
    action,
    detail,
  });
}

async function caller(req: Request) {
  const jwt = req.headers.get("Authorization")?.replace("Bearer ", "");
  if (!jwt) throw new Refused("Please sign in again.", 401);
  const { data, error } = await admin.auth.getUser(jwt);
  if (error || !data.user) throw new Refused("Please sign in again.", 401);
  const { data: me } = await admin
    .from("logins")
    .select("user_id, display_name, role, active")
    .eq("user_id", data.user.id)
    .maybeSingle();
  if (!me?.active) throw new Refused("Your login is turned off.", 403);
  return { id: me.user_id as string, name: me.display_name as string, role: me.role as Role };
}

async function target(userId: unknown) {
  const { data } = await admin
    .from("logins")
    .select("user_id, display_name, role, phone")
    .eq("user_id", String(userId ?? ""))
    .maybeSingle();
  if (!data) throw new Refused("That login doesn't exist.", 404);
  return data as { user_id: string; display_name: string; role: Role; phone: string };
}

function mayManage(me: { role: Role; id: string }, who: { role: Role; user_id: string }) {
  if (who.user_id === me.id) throw new Refused("You can't change your own login here.", 403);
  if (!CAN_GRANT[me.role].includes(who.role)) {
    throw new Refused("Only the Super Admin can change this login.", 403);
  }
}

async function createLogin(
  me: { id: string; name: string; role: Role },
  body: Record<string, unknown>,
  role: Role,
) {
  const phone = checkPhone(body.phone);
  const name = String(body.name ?? "").trim();
  if (name.length < 2) throw new Refused("Please add their name.");
  const code = oneTimeCode();

  const { data: created, error } = await admin.auth.admin.createUser({
    email: emailFor(phone),
    password: code,
    email_confirm: true,
    user_metadata: { name, phone },
  });
  if (error || !created.user) {
    throw new Refused(
      error?.message.includes("already") ? `${phone} already has a login.` : "Couldn't create the login.",
    );
  }

  const { error: rowError } = await admin.from("logins").insert({
    user_id: created.user.id,
    staff_id: body.staffId ?? null,
    display_name: name,
    phone,
    role,
    created_by: me.id,
  });
  if (rowError) {
    await admin.auth.admin.deleteUser(created.user.id);
    throw new Refused("Couldn't save the login. Is this person already linked?");
  }

  await log(me, "Created login", `${name} · ${LABEL[role]}`);
  return { userId: created.user.id, code };
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const reply = (status: number, body: unknown) =>
    new Response(JSON.stringify(body), {
      status,
      headers: { ...cors, "Content-Type": "application/json" },
    });

  try {
    const body = (await req.json()) as Record<string, unknown>;

    const me = await caller(req);

    switch (body.action) {
      case "create": {
        const role = checkRole(body.role);
        if (!CAN_GRANT[me.role].includes(role)) {
          throw new Refused("You can't give that role.", 403);
        }
        return reply(200, await createLogin(me, body, role));
      }
      case "reset_pin": {
        const who = await target(body.userId);
        mayManage(me, who);
        const code = oneTimeCode();
        const { error } = await admin.auth.admin.updateUserById(who.user_id, { password: code });
        if (error) throw new Refused("Couldn't reset the PIN.");
        await admin.from("logins").update({ must_set_pin: true }).eq("user_id", who.user_id);
        await log(me, "Reset PIN", who.display_name);
        return reply(200, { code });
      }
      case "set_role": {
        const who = await target(body.userId);
        mayManage(me, who);
        const role = checkRole(body.role);
        if (!CAN_GRANT[me.role].includes(role)) throw new Refused("You can't give that role.", 403);
        await admin.from("logins").update({ role }).eq("user_id", who.user_id);
        await log(me, "Changed role", `${who.display_name} · ${LABEL[who.role]} → ${LABEL[role]}`);
        return reply(200, { ok: true });
      }
      case "set_active": {
        const who = await target(body.userId);
        mayManage(me, who);
        const active = body.active === true;
        // A ban also ends their current session on every phone.
        await admin.auth.admin.updateUserById(who.user_id, {
          ban_duration: active ? "none" : "876000h",
        });
        await admin.from("logins").update({ active }).eq("user_id", who.user_id);
        await log(me, active ? "Turned login on" : "Turned login off", who.display_name);
        return reply(200, { ok: true });
      }
      default:
        throw new Refused("Unknown action.");
    }
  } catch (e) {
    if (e instanceof Refused) return reply(e.status, { error: e.message });
    console.error(e);
    return reply(500, { error: "Something went wrong. Please try again." });
  }
});
