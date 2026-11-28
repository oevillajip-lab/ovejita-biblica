# Supabase

| Dato | Valor |
| --- | --- |
| Organización | Ovejita Bíblica (separada de cualquier cuenta de trabajo) |
| Proyecto | `ovejita-biblica` |
| Referencia del proyecto | `vpsalqovbrxzeubajsid` |
| Región | São Paulo (`sa-east-1`), la más cercana a Paraguay |
| URL de la API | `https://vpsalqovbrxzeubajsid.supabase.co` |
| Plan | Free |

La clave pública (`sb_publishable_...`) está en el panel: Project Settings → API Keys. Se pasa a la app con `--dart-define`; no se guarda en este repositorio.

## Migraciones aplicadas

| Archivo | Qué hace |
| --- | --- |
| `20261128000000_init.sql` | Tablas de configuración, juegos, personajes, perfil, mascota y billetera, con RLS |
| `20261128000100_lock_trigger_functions.sql` | Impide llamar desde la API a las funciones internas de los triggers |

Los datos iniciales de `seed.sql` también están cargados.

Regla: nunca editar una migración ya aplicada. Cada cambio nuevo es un archivo nuevo con fecha.
