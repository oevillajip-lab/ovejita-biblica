-- La pesca milagrosa y ¡Todos al arca! dejan de ser solo de prueba: los ven
-- todos los jugadores (con su cartel de «¡Nuevo!» hasta nuevo_hasta).
update public.games set solo_probadores = false where id in ('pesca_milagrosa', 'arca_noe');
