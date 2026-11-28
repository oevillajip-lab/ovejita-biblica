// keep-alive: consulta mínima a la base de datos para que el proyecto
// gratuito no se pause por inactividad. La llama un workflow de GitHub
// Actions cada 3 días (.github/workflows/keep-alive.yml).
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

Deno.serve(async () => {
  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_ANON_KEY")!,
  );

  const { error } = await supabase.from("app_config").select("key").limit(1);

  const body = error
    ? { ok: false, error: error.message }
    : { ok: true, at: new Date().toISOString() };

  return new Response(JSON.stringify(body), {
    status: error ? 500 : 200,
    headers: { "Content-Type": "application/json" },
  });
});
