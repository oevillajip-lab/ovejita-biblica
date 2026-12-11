# Funciones del servidor (Edge Functions)

Aquí van las operaciones que **no puede decidir el teléfono**, porque usan la clave secreta o entregan premios.

| Función | Qué hará | Estado |
| --- | --- | --- |
| `delete-account` | Borra la cuenta propia y todos sus datos (exigido por el App Store) | Activa |
| `keep-alive` | Consulta mínima para que el proyecto gratuito no se pause. La llama GitHub Actions cada 3 días | Activa |
| `grant-steps` | Sumar Pasos al terminar un reto o minijuego, con límites diarios para evitar trampas | Pendiente |
| `feed-mascot` | Alimentar a la mascota (descuenta comida, baja el hambre) | Pendiente |
| `submit-duel-answer` | Validar la respuesta de un duelo y pasar el turno | Pendiente |
| `alertas` | Avisa por push, solo al administrador (`admin_config`), las posibles trampas que detecta `sync_offline`. La llama GitHub Actions cada 15 minutos (`alertas.yml`), que además manda el correo con `scripts/avisar_trampas.py` | Activa |
| `send-turn-notification` | Avisar por push al rival que le toca | Pendiente |

Cada función va en su propia carpeta: `functions/grant-steps/index.ts`.

Los secretos se cargan con `supabase secrets set NOMBRE=valor`, nunca en el código.

## Tareas programadas (todas en Supabase, ninguna en GitHub)

Las corre pg_cron con `public._llamar_funcion` (migración
`20261210190000_tareas_en_supabase.sql`). Horas en UTC (Asunción = UTC-3).

| Tarea | Cuándo | Función |
|---|---|---|
| difundir-cada-10-min | cada 10 min | difundir: lo programado (eventos, cumpleaños, vencidos). Lo que entra a la cola para ya sale al instante (disparador notificaciones_difundir_ya) |
| hambre-0805 / 1235 / 1935 | 3 veces por día | hambre |
| alertas-trampas-cada-6h | cada 6 h | alertas |
| avisar-errores-diario | 20:13 Asunción | avisar-errores (correo) |
| avisar-rendimiento | cada hora (minuto 27) | avisar-rendimiento (correo: juegos lentos en un teléfono) |
| copia-diaria | 03:41 Asunción | copia (bucket privado «copias», últimas 14) |

Publicar una versión: función `publicar-version` (desde el panel).
GitHub queda solo para compilar el APK; Contenido, Supabase, Revisar y Correo
están ahí pero solo se corren a mano.
