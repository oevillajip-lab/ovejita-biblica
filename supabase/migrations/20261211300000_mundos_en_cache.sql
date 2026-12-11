-- Sin internet se juega el mundo actual de la Aventura y el siguiente: el
-- teléfono tiene siempre esos 2 bajados (su mapa, sus personajes y sus
-- preguntas). Al pasar de mundo, con conexión, se baja el próximo.
update public.app_config
   set value = value || jsonb_build_object('mundos_adelante', 1)
 where key = 'trivia_offline';
