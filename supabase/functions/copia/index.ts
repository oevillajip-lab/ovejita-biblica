// Copia de seguridad diaria, hecha por Supabase (sin GitHub).
//
// Guarda todas las tablas de public y ci, más auth.users y auth.identities,
// como JSON comprimido en el bucket privado «copias»
// (copia-AAAA-MM-DD.json.gz) y deja las últimas COPIAS_A_GUARDAR. La
// estructura no hace falta: está en supabase/migrations. Para volver atrás:
// scripts/restaurar_copia.py arma el SQL desde un archivo de copia.
//
// La llama pg_cron una vez por día. Si ya hay copia de hoy no hace nada, así
// que llamarla de más no gasta nada.
import postgres from "npm:postgres@3.4.5";
import { createClient } from "npm:@supabase/supabase-js@2";

const BUCKET = "copias";
const COPIAS_A_GUARDAR = 14;

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);

async function comprimir(texto: string): Promise<Uint8Array> {
  const flujo = new Blob([texto]).stream().pipeThrough(new CompressionStream("gzip"));
  return new Uint8Array(await new Response(flujo).arrayBuffer());
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return Response.json({ error: "Método no permitido" }, { status: 405 });
  }
  const sql = postgres(Deno.env.get("SUPABASE_DB_URL")!, { prepare: false, max: 1 });
  try {
    const hoy = new Date().toISOString().slice(0, 10);
    const nombre = `copia-${hoy}.json.gz`;
    const { data: hay, error: listaError } = await admin.storage.from(BUCKET)
      .list("", { limit: 1000, sortBy: { column: "name", order: "asc" } });
    if (listaError) throw listaError;
    if (hay?.some((f) => f.name === nombre)) {
      return Response.json({ ok: true, ya_estaba: nombre });
    }

    const tablas = await sql<{ esquema: string; tabla: string }[]>`
      select table_schema as esquema, table_name as tabla
      from information_schema.tables
      where table_type = 'BASE TABLE'
        and (table_schema in ('public', 'ci')
             or (table_schema = 'auth' and table_name in ('users', 'identities')))
      order by 1, 2`;
    const copia: Record<string, unknown> = { fecha: new Date().toISOString() };
    const filas: Record<string, number> = {};
    for (const { esquema, tabla } of tablas) {
      const datos = await sql`select coalesce(json_agg(t), '[]'::json) as d from ${sql(esquema)}.${sql(tabla)} t`;
      const lista = datos[0].d as unknown[];
      copia[`${esquema}.${tabla}`] = lista;
      filas[`${esquema}.${tabla}`] = lista.length;
    }

    const archivo = await comprimir(JSON.stringify(copia));
    const { error: subirError } = await admin.storage.from(BUCKET)
      .upload(nombre, archivo, { contentType: "application/gzip", upsert: true });
    if (subirError) throw subirError;

    // Quedan solo las últimas copias.
    const copias = [...(hay ?? []).map((f) => f.name), nombre]
      .filter((n) => n.startsWith("copia-")).sort();
    const sobran = copias.slice(0, Math.max(0, copias.length - COPIAS_A_GUARDAR));
    if (sobran.length) {
      const { error: borrarError } = await admin.storage.from(BUCKET).remove(sobran);
      if (borrarError) throw borrarError;
    }

    return Response.json({
      ok: true,
      archivo: nombre,
      kb: Math.round(archivo.length / 1024),
      tablas: tablas.length,
      filas,
      borradas: sobran,
    });
  } catch (err) {
    console.error(err);
    return Response.json({ ok: false, error: String(err) }, { status: 500 });
  } finally {
    await sql.end();
  }
});
