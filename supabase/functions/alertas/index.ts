// Avisa al administrador (y a nadie más) de posibles trampas: manda una
// notificación al teléfono de la cuenta configurada en admin_config
// ("alertas".usuario) con las alertas nuevas de cheat_alerts y las marca
// como avisadas. No recibe datos ni devuelve datos de jugadores: solo hace
// algo si de verdad hay alertas pendientes, así que puede llamarla la tarea
// programada sin clave. La clave de Firebase está en FCM_SERVICE_ACCOUNT.
import { createClient } from "npm:@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "npm:jose@5";

const url = Deno.env.get("SUPABASE_URL")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

type Sa = { project_id: string; client_email: string; private_key: string };

async function accessToken(sa: Sa): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const key = await importPKCS8(sa.private_key, "RS256");
  const jwt = await new SignJWT({ scope: "https://www.googleapis.com/auth/firebase.messaging" })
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

const motivos: Record<string, string> = {
  partidas_sospechosas: "partidas con tiempos imposibles o repetidas",
  saldo_alterado: "el teléfono mostraba más monedas que las reales",
  demasiadas_partidas: "mandó demasiadas partidas juntas",
};

Deno.serve(async () => {
  const { data: alerts } = await admin.from("cheat_alerts")
    .select("id, user_id, reason").is("pushed_at", null).order("id").limit(50);
  if (!alerts?.length) return Response.json({ sent: 0 });

  const { data: adminId } = await admin.rpc("admin_alert_user");
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!adminId || !raw) {
    return Response.json({ sent: 0, reason: adminId ? "no_fcm_secret" : "no_admin" });
  }

  const users = [...new Set(alerts.map((a) => a.user_id))];
  const { data: profiles } = await admin.from("profiles").select("user_id, display_name").in("user_id", users);
  const names = users.map((u) => profiles?.find((p) => p.user_id === u)?.display_name?.trim() || "sin nombre");
  const first = motivos[alerts[0].reason] ?? alerts[0].reason;
  const title = `Posible trampa (${alerts.length})`;
  const body = `${names.slice(0, 3).join(", ")}${names.length > 3 ? "…" : ""}: ${first}. Detalle en tu correo.`;

  const sa = JSON.parse(raw) as Sa;
  const { data: tokens } = await admin.from("push_tokens").select("token").eq("user_id", adminId);
  let sent = 0;
  if (tokens?.length) {
    const token = await accessToken(sa);
    for (const t of tokens) {
      const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
        method: "POST",
        headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            fid: t.token,
            notification: { title, body },
            data: { type: "cheat_alert" },
            android: { priority: "HIGH", notification: { sound: "default" } },
          },
        }),
      });
      if (res.ok) sent++;
      else console.error(`FCM ${res.status}: ${await res.text()}`);
    }
  }
  // Se marcan aunque el teléfono no tenga notificaciones activas: el correo
  // lleva el detalle completo.
  await admin.from("cheat_alerts").update({ pushed_at: new Date().toISOString() })
    .in("id", alerts.map((a) => a.id));
  return Response.json({ sent, alerts: alerts.length });
});
