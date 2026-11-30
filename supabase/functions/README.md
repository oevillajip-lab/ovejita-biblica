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
