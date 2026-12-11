
// Publica una compilación de prueba como la versión oficial (y avisa a los
// jugadores). Se llama desde el panel (botón «Publicar», con la sesión de un
// administrador: panel_soy_admin) o con la clave PUBLICAR_SECRET.
// {accion: "listar"} devuelve la versión publicada y las pruebas más nuevas.
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const REPO = "oevillajip-lab/ovejita-actualizaciones";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const GH_TOKEN = Deno.env.get("GH_PAT_RELEASES")!;
const PUBLISH_SECRET = Deno.env.get("PUBLICAR_SECRET")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;

// El panel la llama desde el navegador (otra dirección): permisos de CORS.
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function responder(datos: unknown, status = 200): Response {
  return Response.json(datos, { status, headers: cors });
}

/** ¿Quien llama es administrador del panel (con su sesión)? */
async function esAdmin(req: Request): Promise<boolean> {
  const auth = req.headers.get("Authorization");
  if (!auth || !ANON_KEY) return false;
  const usuario = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: auth } },
    auth: { persistSession: false },
  });
  const { data, error } = await usuario.rpc("panel_soy_admin", {});
  return !error && data === true;
}

const headers = {
  Authorization: `Bearer ${GH_TOKEN}`,
  Accept: "application/vnd.github+json",
  "X-GitHub-Api-Version": "2022-11-28",
};

Deno.serve(async (req) => {
  try {
    if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
    if (req.method !== "POST") {
      return new Response("Método no permitido", { status: 405, headers: cors });
    }

    const body = await req.json();

    const conClave = !!PUBLISH_SECRET && body.secret === PUBLISH_SECRET;
    if (!conClave && !(await esAdmin(req))) {
      return responder({ error: "No autorizado" }, 401);
    }

    if (!GH_TOKEN || !SERVICE_KEY) {
      throw new Error("Faltan secretos de configuración.");
    }

    const compilacion = String(body.compilacion ?? "").trim();
    const novedades = String(body.novedades ?? "Mejoras y correcciones.");
    const obligatoria = body.obligatoria === true;

    const listResponse = await fetch(
      `https://api.github.com/repos/${REPO}/releases?per_page=100`,
      { headers },
    );

    if (!listResponse.ok) throw new Error("No se pudieron consultar las Releases.");

    const releases = await listResponse.json();

    const pruebas = releases
      .filter((r: any) => /^b\d+$/.test(r.tag_name))
      .sort((a: any, b: any) =>
        Number(a.tag_name.slice(1)) - Number(b.tag_name.slice(1))
      );

    if (body.accion === "listar") {
      const supa = createClient(SUPABASE_URL, SERVICE_KEY);
      const { data: cfg } = await supa
        .from("app_config")
        .select("value")
        .eq("key", "app_release")
        .maybeSingle();
      const publicada = cfg?.value ?? null;
      const desde = Number(publicada?.build ?? 0);
      return responder({
        ok: true,
        publicada,
        pruebas: pruebas
          .filter((r: any) => r.prerelease && !r.draft && Number(r.tag_name.slice(1)) > desde)
          .reverse()
          .slice(0, 5)
          .map((r: any) => ({
            build: Number(r.tag_name.slice(1)),
            nombre: r.name,
            fecha: r.assets?.find((a: any) => a.name.endsWith(".apk"))?.updated_at ?? r.created_at,
          })),
      });
    }

    const tag = compilacion ? `b${compilacion}` : pruebas.at(-1)?.tag_name;

    if (!tag) throw new Error("No hay compilaciones de prueba.");

    const releaseResponse = await fetch(
      `https://api.github.com/repos/${REPO}/releases/tags/${tag}`,
      { headers },
    );

    if (!releaseResponse.ok) throw new Error("No se encontró la prueba solicitada.");

    const release = await releaseResponse.json();
    const numero = Number(tag.slice(1));

    if (release.draft || !release.prerelease) {
      throw new Error("La Release no está marcada como prueba.");
    }

    const asset = release.assets.find((a: any) => a.name.endsWith(".apk"));

    if (!asset) throw new Error(`La compilación ${numero} no tiene APK.`);

    const match = asset.name.match(/^ovi-(.+)-\d+\.apk$/);
    if (!match) throw new Error("El nombre del APK no tiene el formato esperado.");

    const nombre = match[1];
    const url = `https://github.com/${REPO}/releases/download/${tag}/${asset.name}`;

    const supabase = createClient(SUPABASE_URL, SERVICE_KEY);

    const { data: current, error: readError } = await supabase
      .from("app_config")
      .select("value")
      .eq("key", "app_release")
      .maybeSingle();

    if (readError) throw readError;

    const actual = Number(current?.value?.build ?? 0);

    if (numero <= actual) {
      throw new Error(`La compilación ${numero} no supera la publicada (${actual}).`);
    }

    const apkResponse = await fetch(url);
    if (!apkResponse.ok) throw new Error("No se pudo descargar la APK.");

    const apk = await apkResponse.arrayBuffer();
    const hash = await crypto.subtle.digest("SHA-256", apk);
    const sha256 = Array.from(new Uint8Array(hash))
      .map((b) => b.toString(16).padStart(2, "0"))
      .join("");

    const value = {
      version: nombre,
      build: numero,
      url,
      sha256,
      notes: novedades,
      required: obligatoria,
      published_at: new Date().toISOString(),
    };

    const { error: updateError } = await supabase
      .from("app_config")
      .upsert(
        { key: "app_release", value, description: "Versión publicada de la app." },
        { onConflict: "key" },
      );

    if (updateError) throw updateError;

    const editResponse = await fetch(
      `https://api.github.com/repos/${REPO}/releases/${release.id}`,
      {
        method: "PATCH",
        headers: { ...headers, "Content-Type": "application/json" },
        body: JSON.stringify({
          prerelease: false,
          make_latest: "true",
          name: `Ovi ${nombre} (${numero})`,
        }),
      },
    );

    if (!editResponse.ok) {
      throw new Error("Supabase se actualizó, pero GitHub no confirmó la publicación. Revisar antes de reintentar.");
    }

    const noticeResponse = await fetch(
      `${SUPABASE_URL}/functions/v1/aviso-version`,
      {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          apikey: SERVICE_KEY,
          Authorization: `Bearer ${SERVICE_KEY}`,
        },
        body: "{}",
      },
    );

    const notice = await noticeResponse.json();

    if (!noticeResponse.ok || notice.ok !== true) {
      throw new Error("La versión se publicó, pero falló el aviso a los jugadores.");
    }

    return responder({
      ok: true,
      version: nombre,
      build: numero,
      sha256,
      notice,
    });
  } catch (error) {
    return responder(
      { ok: false, error: error instanceof Error ? error.message : String(error) },
      500,
    );
  }
});
