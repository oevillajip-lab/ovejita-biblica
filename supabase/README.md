# Supabase

| Dato | Valor |
| --- | --- |
| Organización | Ovejita Bíblica (separada de cualquier cuenta de trabajo) |
| Proyecto | `ovejita-biblica` |
| Referencia del proyecto | `vpsalqovbrxzeubajsid` |
| Región | São Paulo (`sa-east-1`), la más cercana a Paraguay |
| URL de la API | `https://vpsalqovbrxzeubajsid.supabase.co` |
| Plan | Free |

La URL y la clave publicable (`sb_publishable_...`) vienen cargadas por defecto en `app/lib/core/config/env.dart`. Son públicas por diseño (la seguridad la dan las reglas RLS) y se pueden cambiar al compilar con `--dart-define`. La clave secreta (`service_role`) nunca va en la app ni en este repositorio.

## Migraciones aplicadas

| Archivo | Qué hace |
| --- | --- |
| `20261128000000_init.sql` | Tablas de configuración, juegos, personajes, perfil, mascota y billetera, con RLS |
| `20261128000100_lock_trigger_functions.sql` | Impide llamar desde la API a las funciones internas de los triggers |
| `20261129000000_ovejito_sin_tono_de_piel.sql` | Agrega el personaje ovejito y elimina el tono de piel |
| `20261129010000_pin_de_adulto.sql` | PIN de adulto cifrado y cambio de rango de edad protegido |
| `20261129020000_trivia.sql` | Preguntas de trivia (ocultas para la app), estadísticas, `get_trivia_round` sin respuestas y `answer_trivia` que corrige y da Pasos con tope diario |
| `20261129030000_economia_y_misiones.sql` | Pasos (`player_progress`), Espigas y Talentos (`wallets`), hambre y `feed_mascot`, misiones diarias (`get_daily_missions`, `claim_mission`); `answer_trivia` da Pasos y Espigas |
| `20261129040000_ruleta.sql` | Categorías de preguntas, preguntas nuevas y `get_trivia_question` para la ruleta |
| `20261129050000_perfil.sql` | Color del ícono del jugador (`profiles.avatar_color`) |
| `20261129060000_sin_repetir_y_mapa.sql` | Preguntas sin repetir (`trivia_seen`), 30 preguntas nuevas, avance del mapa (`map_progress`, `complete_stop`) |
| `20261129070000_cambiar_personaje.sql` | Cambiar entre ovejita y ovejito (solo personajes elegibles) |

Los datos iniciales de `seed.sql` también están cargados.

Regla: nunca editar una migración ya aplicada. Cada cambio nuevo es un archivo nuevo con fecha.

## Avisos del asesor de seguridad que son intencionales

- `parental_controls` tiene RLS sin políticas: es a propósito, nadie la lee desde la app.
- Las funciones `parental_pin_status`, `set_parental_pin`, `change_age_group` y `reset_parental_pin` las pueden llamar usuarios con sesión: es a propósito, cada una trabaja solo sobre el usuario que llama.
- Pendiente en el panel: activar "Leaked password protection" (Authentication → Sign In / Providers → Email), si el plan lo permite.

## Partidas, Lámparas y preguntas

- **Partidas por edad:** `ninos` (3 a 11), `jovenes` (12 a 17) y `adultos` (18+).
  Billetera, Pasos, mapa, misiones y preguntas vistas se guardan por partida
  (`slot`); cambiar de grupo de edad cambia de partida. La ovejita es una sola.
- **Lámparas:** máximo 5, +1 cada 30 min (`my_wallet()` las recarga). `start_play`
  gasta una y abre una partida; `complete_stop`, `answer_trivia` y
  `finish_minigame` solo premian dentro de una partida abierta.
  `read_bible_chapter` da 1 por día.
- **Premios una sola vez:** la parada da premio la primera vez; repetirla da 2
  Pasos (máx. 10 veces por día). Una pregunta da su premio la primera vez que se
  acierta.
- **Zonas:** `app_config.map.zone_stops`; la última parada de cada zona es el
  desafío final. `unlock_zone` abre la siguiente por 5 Talentos.
- **Banco de preguntas:** se edita en `tool/preguntas/*.txt` y se genera la
  migración con `python3 tool/generar_preguntas.py` (verifica citas contra la
  VBL). Una pregunta vista no vuelve en 7 días. Lo marcado solo `a` (adultos)
  nunca llega a niños ni jóvenes.
