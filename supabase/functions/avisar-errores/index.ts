
import { createClient } from "npm:@supabase/supabase-js@2";
import nodemailer from "npm:nodemailer@6.9.16";

const admin = createClient(
  Deno.env.get("SUPABASE_URL")!,
  Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  { auth: { persistSession: false } }
);

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return Response.json({ error: "Método no permitido" }, { status: 405 });
  }

  try {
    const { data: config, error: configError } = await admin
      .from("admin_config")
      .select("value")
      .eq("key", "alertas")
      .single();

    if (configError) throw configError;

    const destino = config?.value?.correo;
    if (!destino) throw new Error("Falta el correo del administrador.");

    const { data: errores, error } = await admin.rpc("errores_por_avisar");
    if (error) throw error;

    if (!errores?.length) {
      return Response.json({ sent: 0, message: "Sin errores nuevos." });
    }

    const lineas = [
      `La app tuvo ${errores.length} error(es) nuevo(s):`,
      ""
    ];

    for (const e of errores) {
      const cuando = new Date(e.ultima).toLocaleString("es-PY", {
        timeZone: "America/Asuncion",
        dateStyle: "short",
        timeStyle: "short"
      });

      lineas.push(
        `• ${e.donde} — ${e.mensaje}`,
        `  ${e.veces} vez/veces, ${e.jugadores} jugador(es), versión ${e.version || "?"}, último ${cuando}`
      );

      const pila = (e.pila || "").trim().split("\n").slice(0, 6);
      for (const p of pila) lineas.push(`    ${p}`);
      lineas.push("");
    }

    const usuario = Deno.env.get("SMTP_USER");
    const password = Deno.env.get("SMTP_PASS");

    if (!usuario || !password) {
      throw new Error("Faltan SMTP_USER o SMTP_PASS.");
    }

    const host = Deno.env.get("SMTP_HOST") || "smtp.gmail.com";
    const port = Number(Deno.env.get("SMTP_PORT") || "465");

    const transporter = nodemailer.createTransport({
      host,
      port,
      secure: port === 465,
      auth: { user: usuario, pass: password }
    });

    await transporter.sendMail({
      from: Deno.env.get("SMTP_SENDER") || usuario,
      to: destino,
      subject: `Ovi: ${errores.length} error(es) nuevo(s) en la app`,
      text: lineas.join("\n")
    });

    const hasta = Math.max(...errores.map((e: any) => Number(e.hasta_id)));

    const { error: marcarError } = await admin.rpc(
      "errores_avisados",
      { p_hasta_id: hasta }
    );

    if (marcarError) throw marcarError;

    return Response.json({
      sent: 1,
      errores: errores.length
    });

  } catch (err) {
    console.error(err);
    return Response.json(
      { error: String(err) },
      { status: 500 }
    );
  }
});
