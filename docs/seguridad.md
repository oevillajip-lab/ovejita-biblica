# Seguridad

## Las dos claves de Supabase

| Clave | Dónde va | Para qué |
| --- | --- | --- |
| **Publicable** (`SUPABASE_PUBLISHABLE_KEY`) | En la app (`app/lib/core/config/env.dart`) | Identifica al proyecto. Es pública por diseño: cualquiera podría verla dentro de la app, por eso **no da permisos por sí sola** |
| **Secreta** (`service_role`) | **Solo** en el servidor (`supabase secrets set`) | Saltea todas las reglas. Si se filtra, hay que rotarla de inmediato |

La protección real la dan las **reglas RLS (Row Level Security)**: cada tabla dice quién puede leer o escribir cada fila. Todas las tablas tienen RLS activado desde la primera migración.

## Reglas

1. **Ninguna clave secreta en la app ni en GitHub.** El archivo `.env` está en `.gitignore`. Solo se sube `.env.example`, sin valores.
2. **El teléfono nunca decide premios.** Dar Pasos, validar si una respuesta del duelo es correcta o desbloquear accesorios lo hace una función del servidor. El teléfono solo pide; así nadie puede regalarse monedas modificando la app.
3. **Las respuestas correctas de los duelos no se mandan al teléfono** antes de responder. El servidor las compara.
4. **Cada usuario solo ve y edita sus propios datos** (perfil, ovejita, progreso). Las tablas de configuración (`app_config`, `games`, `characters`) son de solo lectura para la app; solo se editan desde el panel de Supabase.
5. **Menores de edad:** se piden los mínimos datos posibles, sin chat libre (solo mensajes predefinidos), y la cuenta de un niño la crea un adulto. Revisar las reglas de Google Play (Families) y del App Store (Kids) antes de publicar.
6. **PIN de adulto:** se guarda cifrado (bcrypt) en una tabla que la app no puede leer. Cambiar el rango de edad solo se puede con la función del servidor `change_age_group`, que pide el PIN; 5 errores bloquean 10 minutos. Si se olvida, se crea uno nuevo después de volver a iniciar sesión (dentro de 10 minutos).
7. **Si una clave se filtra:** rotarla en el panel de Supabase, actualizar los secretos del servidor y publicar una versión nueva si era la publicable.

## Trivia y Pasos

- La app nunca recibe la respuesta correcta antes de contestar: `trivia_questions` no tiene acceso desde la app y `get_trivia_round` devuelve solo texto, opciones y cita.
- `answer_trivia` corrige en el servidor, suma 10 Pasos por acierto y corta en 200 por día. La billetera y las estadísticas solo se pueden leer desde la app.
- "Mis logros" solo muestra el progreso; no da premios.

## Pasos, Espigas, Talentos y misiones

- `player_progress`, `wallets` y `daily_missions` solo se pueden leer desde la app (sin permiso de escritura, además de RLS).
- Los premios los da `give_rewards` y el avance de misiones `bump_missions`; ninguna se puede llamar desde la app, solo desde otras funciones del servidor (`answer_trivia`, `feed_mascot`, `claim_mission`).
- El hambre la calcula el servidor; la app no puede cambiarla.
- Las preferencias (notificaciones, sonidos, música, vibración) se guardan en el teléfono porque no son datos sensibles.
