-- Memoria: al empezar se ven todas las cartas un momento (segundos) y se
-- dan vuelta. 0 = sin vistazo; hasta 5.
update public.games
   set config = jsonb_set(config, '{web,vistazo_seg}', '1'::jsonb)
 where id = 'memoria' and config ? 'web';
