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

Los datos iniciales de `seed.sql` también están cargados.

Regla: nunca editar una migración ya aplicada. Cada cambio nuevo es un archivo nuevo con fecha.
