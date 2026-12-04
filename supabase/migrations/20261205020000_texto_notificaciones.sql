-- Texto del aviso de la app cuando el teléfono tiene las notificaciones
-- apagadas (se cambia aquí, sin compilar).
insert into public.mensajes_servidor (motivo, texto) values
  ('texto_notificaciones_apagadas',
   'Así no te enteras cuando te desafían o te piden amistad. Actívalas en los ajustes del teléfono: Apps → Ovi → Notificaciones.')
on conflict (motivo) do update set texto = excluded.texto;
