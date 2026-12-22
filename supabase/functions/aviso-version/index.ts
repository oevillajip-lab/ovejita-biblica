// Avisa a todos los teléfonos que hay una versión nueva publicada.
// La llama la tarea "Publicar versión" después de publicar. Solo envía la
// versión que está publicada en app_config y una sola vez por versión
// (queda anotada en app_config 'app_release_aviso'), así que llamarla de
// más no repite avisos. La clave de Firebase está en FCM_SERVICE_ACCOUNT.
import { createClient } from "npm:@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "npm:jose@5";

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);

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

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("ok");
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) return Response.json({ ok: false, reason: "no_fcm_secret" });

  const { data: rel } = await admin.from("app_config").select("value").eq("key", "app_release").maybeSingle();
  const build = Number(rel?.value?.build ?? 0);
  if (!build) return Response.json({ ok: false, reason: "no_release" });
  const { data: sent } = await admin.from("app_config").select("value").eq("key", "app_release_aviso").maybeSingle();
  if (Number(sent?.value?.build ?? 0) >= build) {
    return Response.json({ ok: true, already: true, build });
  }
  // Se anota antes de enviar para que dos llamadas seguidas no dupliquen.
  await admin.from("app_config").upsert({
    key: "app_release_aviso",
    value: { build, at: new Date().toISOString() },
    description: "Última versión avisada por notificación.",
  });

  const sa = JSON.parse(raw) as Sa;
  const token = await accessToken(sa);
  const version = String(rel?.value?.version ?? "");
  const notes = String(rel?.value?.notes ?? "").slice(0, 120);
  const body = notes || "Abrí el juego para actualizar.";
  // A los navegadores (web app) no: la web se pone al día sola.
  const { data: rows } = await admin.from("push_tokens").select("token").neq("plataforma", "web");
  let ok = 0;
  let removed = 0;
  for (const r of rows ?? []) {
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        message: {
          fid: r.token,
          notification: { title: `¡Nueva versión de Ovi${version ? ` (${version})` : ""}!`, body },
          data: { type: "update", build: String(build), destino: "inicio" },
          android: { priority: "HIGH", notification: { sound: "default" } },
        },
      }),
    });
    if (res.ok) {
      ok++;
    } else {
      const err = await res.text();
      if (res.status === 404 || err.includes("UNREGISTERED")) {
        await admin.from("push_tokens").delete().eq("token", r.token);
        removed++;
      } else {
        console.error(`FCM ${res.status}: ${err}`);
      }
    }
  }
  return Response.json({ ok: true, build, sent: ok, removed });
});
