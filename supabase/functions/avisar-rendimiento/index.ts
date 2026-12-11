// Avisa por correo al administrador cuando un juego anduvo lento en el
// teléfono de un jugador (cuadros por segundo por debajo de app_config
// "rendimiento"). La llama pg_cron cada hora; si no hay partidas lentas
// nuevas, termina enseguida sin mandar nada. Cada partida se avisa una vez.
// Informe completo: select * from rendimiento_informe(30);
import { createClient } from "npm:@supabase/supabase-js@2";
import nodemailer from "npm:nodemailer@6.9.16";

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } },
);

type Lenta = {
  play_id: number;
  jugador: string;
  juego: string;
  terminada: string;
  fps: number | null;
  fps_bajo: number | null;
  memoria_gb: number | null;
  nucleos: number | null;
  resolucion: number | null;
  webgl: boolean | null;
  marca: string | null;
  modelo: string | null;
  sistema: string | null;
  memoria_mb: number | null;
  poca_memoria: boolean | null;
  version_app: string | null;
};

function fecha(iso: string): string {
  return new Date(iso).toLocaleString("es-PY", {
    timeZone: "America/Asuncion",
    dateStyle: "short",
    timeStyle: "short",
  });
}

function telefono(l: Lenta): string {
  if (!l.modelo) return "teléfono sin anotar (versión vieja de la app)";
  const memoria = l.memoria_mb
    ? `${(l.memoria_mb / 1024).toFixed(1)} GB`
    : (l.memoria_gb ? `${l.memoria_gb} GB` : "? GB");
  return `${l.marca ?? ""} ${l.modelo} · ${l.sistema ?? "?"} · ${memoria} de memoria` +
    `${l.poca_memoria ? " (gama baja)" : ""} · ${l.nucleos ?? "?"} núcleos`;
}

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return Response.json({ error: "Método no permitido" }, { status: 405 });
  }
  try {
    const { data: lentas, error } = await admin.rpc("rendimiento_por_avisar");
    if (error) throw error;
    if (!lentas?.length) {
      return Response.json({ sent: 0, message: "Sin partidas lentas nuevas." });
    }

    const { data: config, error: configError } = await admin
      .from("admin_config")
      .select("value")
      .eq("key", "alertas")
      .single();
    if (configError) throw configError;
    const destino = config?.value?.correo;
    if (!destino) throw new Error("Falta el correo del administrador.");

    const { data: umbral } = await admin
      .from("app_config")
      .select("value")
      .eq("key", "rendimiento")
      .single();

    // Agrupadas por jugador, teléfono y juego: una línea por combinación.
    const grupos = new Map<string, Lenta[]>();
    for (const l of lentas as Lenta[]) {
      const k = `${l.jugador}|${l.modelo}|${l.juego}`;
      grupos.set(k, [...(grupos.get(k) ?? []), l]);
    }

    const lineas = [
      `${lentas.length} partida(s) anduvieron lentas (menos de ` +
      `${umbral?.value?.fps_minimo ?? "?"} cuadros por segundo de promedio o ` +
      `menos de ${umbral?.value?.fps_bajo_minimo ?? "?"} en el peor momento; ` +
      `fluido es 60):`,
      "",
    ];
    for (const g of grupos.values()) {
      const l = g[g.length - 1];
      const fps = g.map((x) => x.fps ?? 0);
      const peor = Math.min(...g.map((x) => x.fps_bajo ?? 0));
      lineas.push(
        `• ${l.jugador} — ${l.juego}: ${g.length} partida(s), ` +
          `${Math.round(fps.reduce((a, b) => a + b, 0) / fps.length)} cuadros/s de promedio, ` +
          `peor momento ${peor}`,
        `  ${telefono(l)}`,
        `  Dibujo: ${l.webgl ? "placa de video" : "procesador (sin placa de video)"}, ` +
          `resolución ${l.resolucion ?? "?"}x · app ${l.version_app ?? "?"} · última ${fecha(l.terminada)}`,
        "",
      );
    }
    lineas.push(
      "Informe completo por teléfono y juego (en Supabase, SQL):",
      "  select * from rendimiento_informe(30);",
    );

    const usuario = Deno.env.get("SMTP_USER");
    const password = Deno.env.get("SMTP_PASS");
    if (!usuario || !password) throw new Error("Faltan SMTP_USER o SMTP_PASS.");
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
      subject: `Ovi: juegos lentos en ${grupos.size} teléfono(s)/juego(s)`,
      text: lineas.join("\n"),
    });

    const { error: marcarError } = await admin.rpc("rendimiento_avisados", {
      p_ids: (lentas as Lenta[]).map((l) => l.play_id),
    });
    if (marcarError) throw marcarError;

    return Response.json({ sent: 1, partidas: lentas.length });
  } catch (err) {
    console.error(err);
    return Response.json({ error: String(err) }, { status: 500 });
  }
});
