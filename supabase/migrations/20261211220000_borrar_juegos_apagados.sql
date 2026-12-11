-- permite-borrar: games, minigame_progress, juegos_desbloqueados
-- Fuera los juegos apagados que ya no tienen código en la app: La ovejita
-- corredora, Toca rápido (zorritos) y La oveja perdida. Las partidas viejas
-- (plays) quedan como historial de premios ya dados.
delete from public.minigame_progress where game in ('corredora', 'zorritos', 'oveja_perdida');
delete from public.juegos_desbloqueados where juego in ('corredora', 'zorritos', 'oveja_perdida');
delete from public.games where id in ('corredora', 'zorritos', 'oveja_perdida') and enabled = false;
