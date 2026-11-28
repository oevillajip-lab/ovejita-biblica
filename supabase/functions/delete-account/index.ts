// delete-account: borra la cuenta del usuario que la pide y, en cascada,
// su perfil, su mascota y su billetera. Usa la clave secreta del servidor,
// que nunca sale de Supabase. Solo puede borrar la cuenta propia.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "npm:@supabase/supabase-js@2";

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });

Deno.serve(async (req) => {
  if (req.method !== "POST") return json({ error: "Método no permitido" }, 405);

  const authHeader = req.headers.get("Authorization");
  if (!authHeader) return json({ error: "Falta iniciar sesión" }, 401);

  const url = Deno.env.get("SUPABASE_URL")!;

  // Identificar al usuario con su propio token.
  const userClient = createClient(url, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data: { user }, error: userError } = await userClient.auth.getUser();
  if (userError || !user) return json({ error: "Sesión no válida" }, 401);

  // Borrar con permisos de administrador, solo ese usuario.
  const admin = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);
  const { error } = await admin.auth.admin.deleteUser(user.id);
  if (error) return json({ error: "No se pudo borrar la cuenta" }, 500);

  return json({ ok: true });
});
