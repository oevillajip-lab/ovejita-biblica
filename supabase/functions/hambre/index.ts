// Avisa a cada jugador que su ovejita tiene hambre, a la mañana, al
// mediodía y a la noche (hora de Paraguay). La llama la tarea programada
// comida.yml. No recibe datos: el servidor decide la franja con su reloj y
// anota cada aviso en hunger_notices, así cada jugador recibe como mucho uno
// por franja aunque la llamen de más. La clave de Firebase está en el
// secreto FCM_SERVICE_ACCOUNT (nunca en la app).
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

Deno.serve(async () => {
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) return Response.json({ sent: 0, reason: "no_fcm_secret" });
  const { data: avisos, error } = await admin.rpc("hambre_por_avisar");
  if (error) return Response.json({ sent: 0, error: error.message }, { status: 500 });
  if (!avisos?.length) return Response.json({ sent: 0 });

  const sa = JSON.parse(raw) as Sa;
  const token = await accessToken(sa);
  let sent = 0;
  for (const a of avisos as { user_id: string; nombre: string; triste: boolean }[]) {
    const title = a.triste ? `${a.nombre} está triste` : `${a.nombre} tiene hambre`;
    const body = a.triste ? "¡Tengo hambre! ¿Me das de comer?" : "Tengo hambre… ¿me das de comer?";
    const { data: rows } = await admin.from("push_tokens").select("token").eq("user_id", a.user_id);
    for (const r of rows ?? []) {
      const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
        method: "POST",
        headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            fid: r.token,
            notification: { title, body },
            data: { type: "hambre", destino: "comer" },
            android: { priority: "HIGH", notification: { sound: "default" } },
          },
        }),
      });
      if (res.ok) {
        sent++;
      } else {
        const err = await res.text();
        if (res.status === 404 || err.includes("UNREGISTERED")) {
          await admin.from("push_tokens").delete().eq("token", r.token);
        } else {
          console.error(`FCM ${res.status}: ${err}`);
        }
      }
    }
  }
  return Response.json({ sent });
});
