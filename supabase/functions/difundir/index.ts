// Manda al teléfono las notificaciones de la cola (tabla notificaciones):
// eventos que empiezan, anuncios, saludos de cumpleaños, premios de
// maratón y lo que se mande con avisar(...) desde el panel. Antes prepara la
// cola (notificaciones_preparar). No recibe datos ni devuelve datos de
// jugadores: solo manda lo que ya está pendiente, así que puede llamarla la
// tarea programada sin clave. La clave de Firebase está en
// FCM_SERVICE_ACCOUNT.
import { createClient } from "npm:@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "npm:jose@5";

const url = Deno.env.get("SUPABASE_URL")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

type Sa = { project_id: string; client_email: string; private_key: string };
type Pendiente = {
  id: number;
  titulo: string;
  cuerpo: string;
  datos: Record<string, unknown>;
  tokens: string[];
};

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
  const data = await res.json();
  return data.access_token;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("ok");
  const { error: errPrep } = await admin.rpc("notificaciones_preparar");
  if (errPrep) {
    console.error(`preparar: ${errPrep.message}`);
    return Response.json({ ok: false }, { status: 500 });
  }
  const { data, error } = await admin.rpc("notificaciones_para_enviar", { p_limite: 300 });
  if (error) {
    console.error(`pendientes: ${error.message}`);
    return Response.json({ ok: false }, { status: 500 });
  }
  const pendientes = (data ?? []) as Pendiente[];
  if (pendientes.length === 0) return Response.json({ ok: true, enviadas: 0 });

  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) return Response.json({ ok: false, reason: "no_fcm_secret" }, { status: 500 });
  const sa = JSON.parse(raw) as Sa;
  const token = await accessToken(sa);

  const hechas: number[] = [];
  let enviadas = 0;
  for (const n of pendientes) {
    // Los datos de FCM tienen que ser texto.
    const datos: Record<string, string> = {};
    for (const [k, v] of Object.entries(n.datos ?? {})) datos[k] = String(v);
    for (const fid of n.tokens) {
      const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
        method: "POST",
        headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          message: {
            fid,
            notification: { title: n.titulo, body: n.cuerpo },
            data: datos,
            android: { priority: "HIGH", notification: { sound: "default" } },
          },
        }),
      });
      if (res.ok) {
        enviadas++;
      } else {
        const err = await res.text();
        if (res.status === 404 || err.includes("UNREGISTERED")) {
          await admin.from("push_tokens").delete().eq("token", fid);
        } else {
          console.error(`FCM ${res.status}: ${err}`);
        }
      }
    }
    // Sin teléfono registrado igual queda hecha (ya está en la campanita).
    hechas.push(n.id);
  }
  const { error: errFin } = await admin.rpc("notificaciones_enviadas", { p_ids: hechas });
  if (errFin) console.error(`marcar: ${errFin.message}`);
  return Response.json({ ok: true, enviadas, notificaciones: hechas.length });
});
