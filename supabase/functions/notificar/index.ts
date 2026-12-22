// Envía notificaciones (Firebase Cloud Messaging v1) cuando un jugador hace
// algo que le importa a otro: le toca jugar un desafío, terminó,
// lo rechazaron, le pidieron amistad, se la aceptaron, lo invitaron a un
// rebaño, le mandaron un mensaje o pidieron entrar a su rebaño. Verifica en la base que el evento sea
// real antes de avisar. La clave de Firebase está en el secreto
// FCM_SERVICE_ACCOUNT (nunca en la app).
import { createClient } from "npm:@supabase/supabase-js@2";
import { importPKCS8, SignJWT } from "npm:jose@5";

const url = Deno.env.get("SUPABASE_URL")!;
const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const admin = createClient(url, serviceKey, { auth: { persistSession: false } });

type Sa = { project_id: string; client_email: string; private_key: string };
let cachedToken: { value: string; exp: number } | null = null;

async function accessToken(sa: Sa): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.exp > now + 60) return cachedToken.value;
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
  cachedToken = { value: data.access_token, exp: now + (data.expires_in ?? 3600) };
  return cachedToken.value;
}

// Deja anotado cada envío (push_envios) para saber si a alguien le llegó.
async function anotar(userId: string, tipo: string, telefonos: number, enviados: number, motivo: string | null) {
  const { error } = await admin.from("push_envios").insert({ user_id: userId, tipo, telefonos, enviados, motivo });
  if (error) console.error(`push_envios: ${error.message}`);
}

async function sendTo(userId: string, title: string, body: string, data: Record<string, string>) {
  const tipo = data.type ?? "";
  const raw = Deno.env.get("FCM_SERVICE_ACCOUNT");
  if (!raw) {
    await anotar(userId, tipo, 0, 0, "no_fcm_secret");
    return { sent: 0, reason: "no_fcm_secret" };
  }
  const sa = JSON.parse(raw) as Sa;
  const { data: rows } = await admin.from("push_tokens").select("token").eq("user_id", userId);
  if (!rows?.length) {
    await anotar(userId, tipo, 0, 0, "sin_telefono");
    return { sent: 0, reason: "no_tokens" };
  }
  const token = await accessToken(sa);
  let sent = 0;
  let motivo: string | null = null;
  for (const r of rows) {
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        message: {
          fid: r.token,
          notification: { title, body },
          data,
          android: { priority: "HIGH", notification: { sound: "default" } },
        },
      }),
    });
    if (res.ok) {
      sent++;
    } else {
      // Teléfono dado de baja o ID inválido: se borra para no reintentar.
      const err = await res.text();
      if (res.status === 404 || err.includes("UNREGISTERED")) {
        await admin.from("push_tokens").delete().eq("token", r.token);
        motivo = "telefono_dado_de_baja";
      } else {
        console.error(`FCM ${res.status}: ${err}`);
        motivo = `fcm_${res.status}: ${err.slice(0, 200)}`;
      }
    }
  }
  await anotar(userId, tipo, rows.length, sent, motivo);
  return { sent };
}

// Horas para jugar un desafío: del servidor (desafios.vence_horas).
async function horasDesafio(): Promise<number> {
  const { data } = await admin.from("app_config").select("value").eq("key", "desafios").maybeSingle();
  return Number(data?.value?.vence_horas ?? 24);
}

// Horas de cada turno de ¡A girar! (desafios.ruleta.turno_horas).
async function turnoHoras(): Promise<number> {
  const { data } = await admin.from("app_config").select("value").eq("key", "desafios").maybeSingle();
  return Number(data?.value?.ruleta?.turno_horas ?? 24);
}

async function nameOf(userId: string): Promise<string> {
  const { data: p } = await admin.from("profiles").select("display_name").eq("user_id", userId).maybeSingle();
  const { data: m } = await admin.from("mascots").select("name").eq("user_id", userId).maybeSingle();
  return (p?.display_name?.trim() || m?.name || "Un amigo").slice(0, 24);
}

// La web app (navegador) llama desde otra dirección: el navegador primero
// pregunta (OPTIONS) y cada respuesta tiene que decir que se permite.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const res = await atender(req);
  for (const [k, v] of Object.entries(cors)) res.headers.set(k, v);
  return res;
});

async function atender(req: Request): Promise<Response> {
  if (req.method !== "POST") return new Response("ok");
  const jwt = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
  const { data: auth } = await admin.auth.getUser(jwt);
  const me = auth?.user?.id;
  if (!me) return Response.json({ ok: false }, { status: 401 });
  const body = await req.json().catch(() => ({}));
  const myName = await nameOf(me);

  // Modo desafío (Trivia y Girar): nuevo desafío, resultado o rechazo.
  if (body.type === "desafio" && body.desafio_id) {
    const { data: d } = await admin.from("desafios").select("*").eq("id", body.desafio_id).maybeSingle();
    if (!d || (d.retador !== me && d.rival !== me)) return Response.json({ ok: false });
    const otro = d.retador === me ? d.rival : d.retador;
    const nombres: Record<string, string> = {
      trivia: "Trivia", girar: "¡A girar!", laberinto: "El laberinto",
      memoria: "Memoria", bloques: "Bloques del templo", honda: "La honda de David",
      rebano: "Junta tu rebaño",
    };
    const juego = nombres[d.juego] ?? "Trivia";
    const datos = { type: "desafio", desafio_id: String(d.id), destino: `desafio:${d.id}` };
    if (d.estado === "esperando" && d.retador === me) {
      const titulo = d.revancha_de
        ? `${myName} te pide la revancha en ${juego}`
        : `${myName} te desafió a ${juego}`;
      return Response.json(await sendTo(otro, titulo, `¡Te toca jugar! Tienes ${await horasDesafio()} horas.`, datos));
    }
    // ¡A girar! por turnos: fallé y ahora le toca al otro.
    if ((d.estado === "rival" && d.rival === otro) || (d.estado === "retador" && d.retador === otro)) {
      const horas = await turnoHoras();
      return Response.json(await sendTo(otro, `¡Te toca en ${juego}!`,
        `${myName} falló. Gira la ruleta: tienes ${horas} horas.`, datos));
    }
    if (d.estado === "rechazado" && d.rival === me) {
      return Response.json(await sendTo(otro, "Desafío rechazado", `${myName} no aceptó tu desafío de ${juego}.`, datos));
    }
    if (d.estado === "terminado") {
      let mios = String(d.retador === me ? d.retador_aciertos : d.rival_aciertos);
      let suyos = String(d.retador === me ? d.rival_aciertos : d.retador_aciertos);
      // Minijuegos: se muestran tiempos o puntos, no el valor interno.
      if (!["trivia", "girar"].includes(d.juego)) {
        const { data: marcas } = await admin.from("desafio_marcas").select("*").eq("desafio_id", d.id);
        const marca = (uid: string) => {
          type Marca = { user_id: string; ms: number | null; puntos: number | null; completo: boolean | null };
          const m = ((marcas ?? []) as Marca[]).find((x) => x.user_id === uid);
          if (!m || m.ms == null) return "sin terminar";
          if (d.juego === "honda") return `${m.puntos ?? 0} puntos`;
          if (d.juego === "rebano") return `${m.puntos ?? 0} ${m.puntos === 1 ? "oveja" : "ovejas"}`;
          if (d.juego !== "bloques" && !m.completo) return "sin terminar";
          const seg = m.ms / 1000;
          const min = Math.floor(seg / 60);
          const resto = (seg - min * 60).toFixed(1).replace(".", ",");
          return min > 0 ? `${min}:${resto.padStart(4, "0")}` : `${resto} s`;
        };
        mios = marca(me);
        suyos = marca(otro);
      }
      // Si empataron en lo principal, se dice qué desempató.
      const motivos: Record<string, string> = {
        tiempo: "por tiempo", corazones: "por corazones", espigas: "por espigas",
        intentos: "por menos intentos", filas: "por filas", piezas: "por piezas",
        piedras: "por menos piedras", golpes: "por menos golpes recibidos",
        ultima: "por juntar la última antes", aciertos: "por aciertos",
        aguanto: "por tiempo", puntos: "por puntos", ovejas: "por ovejas",
      };
      let desempate = "";
      if (!d.empate && !d.abandono) {
        const { data: mk } = await admin.rpc("_desafio_marcador", { p_id: d.id, p_yo: otro });
        const filas = (mk?.filas ?? []) as { id: string }[];
        const decidio = mk?.decidio as string | undefined;
        if (decidio && filas.length > 0 && filas[0].id !== decidio && motivos[decidio]) {
          desempate = ` Desempate ${motivos[decidio]}.`;
        }
      }
      const msg = (d.abandono === me
        ? `${myName} abandonó: ¡ganaste una perla!`
        : d.empate
        ? `Empataron (${suyos} y ${mios}).`
        : d.ganador === otro
        ? `¡Ganaste (${suyos} contra ${mios}) y te llevas una perla!`
        : `Ganó ${myName} (${mios} contra ${suyos}).`) + desempate;
      return Response.json(await sendTo(otro, `Desafío de ${juego} terminado`, msg, datos));
    }
    return Response.json({ ok: false });
  }

  // Invitación a un rebaño: se avisa solo si la invitación existe y es mía.
  if (body.type === "rebano" && body.to) {
    const { data: inv } = await admin.from("rebano_invitaciones").select("rebano_id")
      .eq("user_id", body.to).eq("de", me).order("creada", { ascending: false }).limit(1).maybeSingle();
    if (!inv) return Response.json({ ok: false });
    const { data: r } = await admin.from("rebanos").select("nombre").eq("id", inv.rebano_id).maybeSingle();
    if (!r) return Response.json({ ok: false });
    return Response.json(await sendTo(body.to, "Te invitaron a un rebaño",
      `${myName} te invita a «${r.nombre}». ¡Sumen perlas juntos!`, { type: "rebano", destino: `rebano_invitacion:${inv.rebano_id}` }));
  }

  // Mensaje predefinido (al rebaño o a un amigo): avisa a quienes tienen los
  // avisos de mensajes encendidos.
  if (body.type === "mensaje" && body.mensaje_id) {
    const { data: a } = await admin.rpc("_mensaje_aviso", { p_id: Number(body.mensaje_id), p_de: me });
    if (!a) return Response.json({ ok: false });
    const destinos = (a.destinos ?? []) as string[];
    const titulo = a.canal === "rebano" ? `${myName} en «${a.rebano}»` : `${myName} te escribió`;
    let sent = 0;
    for (const d of destinos) {
      const r = await sendTo(d, titulo, a.texto, {
        type: "mensaje", canal: a.canal,
        destino: a.canal === "rebano" ? "mensajes_rebano" : `mensajes:${me}`,
      });
      sent += r.sent ?? 0;
    }
    return Response.json({ sent });
  }

  // Pedido para entrar a un rebaño: se avisa al pastor.
  if (body.type === "rebano_solicitud" && body.rebano_id) {
    const { data: s } = await admin.from("rebano_solicitudes").select("rebano_id")
      .eq("rebano_id", Number(body.rebano_id)).eq("user_id", me).maybeSingle();
    if (!s) return Response.json({ ok: false });
    const { data: r } = await admin.from("rebanos").select("nombre, dueno").eq("id", s.rebano_id).maybeSingle();
    if (!r) return Response.json({ ok: false });
    return Response.json(await sendTo(r.dueno, "Quieren entrar a tu rebaño",
      `${myName} pidió entrar a «${r.nombre}».`,
      { type: "rebano", destino: `rebano_solicitud:${s.rebano_id}` }));
  }

  if ((body.type === "friend_request" || body.type === "friend_accepted") && body.to) {
    const { data: f } = await admin.from("friendships").select("*")
      .or(`and(requester.eq.${me},addressee.eq.${body.to}),and(requester.eq.${body.to},addressee.eq.${me})`)
      .maybeSingle();
    if (!f) return Response.json({ ok: false });
    if (body.type === "friend_request" && f.status === "pending" && f.requester === me) {
      return Response.json(await sendTo(body.to, "Nueva solicitud de amistad", `${myName} quiere ser tu amigo en Ovi.`, { type: "friend_request", destino: `amistad:${me}` }));
    }
    if (body.type === "friend_accepted" && f.status === "accepted") {
      return Response.json(await sendTo(body.to, "¡Nuevo amigo!", `Tú y ${myName} ya son amigos. ¡Desafíalo!`, { type: "friend_accepted", destino: `amistad:${me}` }));
    }
  }
  return Response.json({ ok: false });
}
