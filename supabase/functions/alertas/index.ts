// Avisa al administrador (y a nadie más) de posibles trampas:
// 1) Push al teléfono (admin_config "alertas".usuario) -> pushed_at
// 2) Correo con detalle (admin_config "alertas".correo) -> notified_at
// Si no hay alertas pendientes, termina enseguida sin gastar envíos.
import { createClient } from "npm:@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "npm:jose@5";
import nodemailer from "npm:nodemailer@6.9.16";

const url = Deno.env.get("SUPABASE_URL")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

type Sa = { project_id: string; client_email: string; private_key: string };

async function accessToken(sa: Sa): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const key = await importPKCS8(sa.private_key, "RS256");
  const jwt = await new SignJWT({
    scope: "https://www.googleapis.com/auth/firebase.messaging",
  })
    .setProtectedHeader({ alg: "RS256", typ: "JWT" })
    .setIssuer(sa.client_email)
    .setAudience("https://oauth2.googleapis.com/token")
    .setIssuedAt(now)
    .setExpirationTime(now + 3600)
    .sign(key);
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: jwt,
    }),
  });
  return (await res.json()).access_token;
}

const motivosPush: Record<string, string> = {
  partidas_sospechosas: "partidas con tiempos imposibles o repetidas",
  saldo_alterado: "el teléfono mostraba más monedas que las reales",
  demasiadas_partidas: "mandó demasiadas partidas juntas",
};

const motivosCorreo: Record<string, string> = {
  partidas_sospechosas:
    "Partidas sin conexión con tiempos imposibles, superpuestas o repetidas",
  saldo_alterado:
    "El teléfono mostraba más monedas o espigas que las reales",
  demasiadas_partidas: "Mandó demasiadas partidas sin conexión de una vez",
};

function formatearFecha(iso: string): string {
  const partes = new Intl.DateTimeFormat("es-PY", {
    timeZone: "America/Asuncion",
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
    hourCycle: "h23",
  }).formatToParts(new Date(iso));
  const p = (t: string) => partes.find((x) => x.type === t)?.value ?? "";
  return `${p("day")}/${p("month")}/${p("year")} ${p("hour")}:${p("minute")}`;
}

async function enviarPush() {
  const { data: alerts } = await admin
    .from("cheat_alerts")
    .select("id, user_id, reason")
    .is("pushed_at", null)
    .order("id")
    .limit(50);

  if (!alerts?.length) return { pushed: 0, pushAlerts: 0 };

  const { data: adminId } = await admin.rpc("admin_alert_user");
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!adminId || !raw) {
    return {
      pushed: 0,
      pushAlerts: alerts.length,
      pushReason: adminId ? "no_fcm_secret" : "no_admin",
    };
  }

  const users = [...new Set(alerts.map((a) => a.user_id))];
  const { data: profiles } = await admin
    .from("profiles")
    .select("user_id, display_name")
    .in("user_id", users);

  const names = users.map(
    (u) =>
      profiles?.find((p) => p.user_id === u)?.display_name?.trim() ||
      "sin nombre",
  );
  const first = motivosPush[alerts[0].reason] ?? alerts[0].reason;
  const title = `Posible trampa (${alerts.length})`;
  const body = `${names.slice(0, 3).join(", ")}${names.length > 3 ? "…" : ""}: ${first}. Detalle en tu correo.`;

  const sa = JSON.parse(raw) as Sa;
  const { data: tokens } = await admin
    .from("push_tokens")
    .select("token")
    .eq("user_id", adminId);

  let sent = 0;
  if (tokens?.length) {
    const token = await accessToken(sa);
    for (const t of tokens) {
      const res = await fetch(
        `https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${token}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: {
              fid: t.token,
              notification: { title, body },
              data: { type: "cheat_alert", destino: "inicio" },
              android: { priority: "HIGH", notification: { sound: "default" } },
            },
          }),
        },
      );
      if (res.ok) sent++;
      else console.error(`FCM ${res.status}: ${await res.text()}`);
    }
  }

  await admin
    .from("cheat_alerts")
    .update({ pushed_at: new Date().toISOString() })
    .in(
      "id",
      alerts.map((a) => a.id),
    );

  return { pushed: sent, pushAlerts: alerts.length };
}

async function enviarCorreo() {
  const { data: alerts, error: alertsError } = await admin
    .from("cheat_alerts")
    .select("id, user_id, reason, detail, slot, created_at")
    .is("notified_at", null)
    .order("id")
    .limit(200);

  if (alertsError) throw alertsError;
  if (!alerts?.length) return { emailed: 0 };

  const { data: config, error: configError } = await admin
    .from("admin_config")
    .select("value")
    .eq("key", "alertas")
    .single();

  if (configError) throw configError;
  const destino = (config?.value as { correo?: string } | null)?.correo?.trim();
  if (!destino) throw new Error("Falta el correo del administrador.");

  const usuario = Deno.env.get("SMTP_USER");
  const password = Deno.env.get("SMTP_PASS");
  if (!usuario || !password) {
    throw new Error("Faltan SMTP_USER o SMTP_PASS.");
  }

  const users = [...new Set(alerts.map((a) => a.user_id as string))];
  const { data: profiles } = await admin
    .from("profiles")
    .select("user_id, display_name")
    .in("user_id", users);

  const nombres = new Map<string, string>();
  for (const p of profiles ?? []) {
    nombres.set(p.user_id, p.display_name?.trim() || "sin nombre");
  }

  const correos = new Map<string, string>();
  await Promise.all(
    users.map(async (uid) => {
      const { data } = await admin.auth.admin.getUserById(uid);
      correos.set(uid, data?.user?.email ?? "sin correo");
    }),
  );

  const lineas = [`Ovi detectó ${alerts.length} posible(s) trampa(s):`, ""];
  for (const a of alerts) {
    const nombre = nombres.get(a.user_id) || "sin nombre";
    const email = correos.get(a.user_id) || "sin correo";
    lineas.push(
      `• ${formatearFecha(a.created_at)} — ${nombre} (${email}, partida ${a.slot})`,
      `  ${motivosCorreo[a.reason] ?? a.reason}`,
      `  Detalle: ${JSON.stringify(a.detail)}`,
      "",
    );
  }
  lineas.push(
    "Los premios de esas partidas no se entregaron: el servidor las rechazó.",
  );

  const host = Deno.env.get("SMTP_HOST") || "smtp.gmail.com";
  const port = Number(Deno.env.get("SMTP_PORT") || "465");

  const transporter = nodemailer.createTransport({
    host,
    port,
    secure: port === 465,
    auth: { user: usuario, pass: password },
  });

  await transporter.sendMail({
    from: Deno.env.get("SMTP_SENDER") || usuario,
    to: destino,
    subject: `Ovi: ${alerts.length} posible(s) trampa(s)`,
    text: lineas.join("\n"),
  });

  await admin
    .from("cheat_alerts")
    .update({ notified_at: new Date().toISOString() })
    .in(
      "id",
      alerts.map((a) => a.id),
    );

  return { emailed: alerts.length };
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return Response.json({ error: "Método no permitido" }, { status: 405 });
  }
  try {
    const push = await enviarPush();
    const mail = await enviarCorreo();
    return Response.json({ ...push, ...mail });
  } catch (err) {
    console.error(err);
    return Response.json({ error: String(err) }, { status: 500 });
  }
});
