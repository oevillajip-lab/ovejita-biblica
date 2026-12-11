-- La pesca milagrosa con caña: barca de costado con la ovejita adentro, peces
-- que se dan vuelta, peligros (piedras, cangrejos, anguilas, medusas, pez globo,
-- peces malos) y el pez dorado en la luz. Lista nueva de dibujos que usa
-- (assets/juegos/mar/fauna y mar/pesca) y puntos: entra pez_dorado; salen
-- red_llena y cangrejo, que ya no se juegan.
update public.games
   set config = jsonb_set(config, '{web,usa}', '["assets/juegos_web/_comun/phaser.min.js", "assets/juegos/fondos/carrera-galilea.webp", "assets/juegos/lado/carnerito-cabeza-feliz.png", "assets/juegos/lado/carnerito-cabeza.png", "assets/juegos/lado/carnerito-cola.png", "assets/juegos/lado/carnerito-cuerpo.png", "assets/juegos/lado/ovejita-cabeza-feliz.png", "assets/juegos/lado/ovejita-cabeza.png", "assets/juegos/lado/ovejita-cola.png", "assets/juegos/lado/ovejita-cuerpo.png", "assets/juegos/mar/fauna/angel.png", "assets/juegos/mar/fauna/anguila.png", "assets/juegos/mar/fauna/bagre.png", "assets/juegos/mar/fauna/ballena.png", "assets/juegos/mar/fauna/ballesta.png", "assets/juegos/mar/fauna/barracuda.png", "assets/juegos/mar/fauna/caballito.png", "assets/juegos/mar/fauna/cangrejo.png", "assets/juegos/mar/fauna/caracol.png", "assets/juegos/mar/fauna/cirujano.png", "assets/juegos/mar/fauna/colmillo.png", "assets/juegos/mar/fauna/ermitano.png", "assets/juegos/mar/fauna/escorpion.png", "assets/juegos/mar/fauna/espada.png", "assets/juegos/mar/fauna/estrella.png", "assets/juegos/mar/fauna/globo.png", "assets/juegos/mar/fauna/medusa.png", "assets/juegos/mar/fauna/morena.png", "assets/juegos/mar/fauna/nautilo.png", "assets/juegos/mar/fauna/payaso.png", "assets/juegos/mar/fauna/pirana.png", "assets/juegos/mar/fauna/pulpo.png", "assets/juegos/mar/fauna/raya.png", "assets/juegos/mar/fauna/rosado.png", "assets/juegos/mar/fauna/tiburon.png", "assets/juegos/mar/fauna/tortuga.png", "assets/juegos/mar/fauna/volador.png", "assets/juegos/mar/pesca/anzuelo.png", "assets/juegos/mar/pesca/barca.png", "assets/juegos/mar/pesca/boya.png", "assets/juegos/mar/pesca/cana.png", "assets/juegos/mar/pesca/remo.png", "assets/juegos/obstaculos/piedra.png"]'::jsonb)
 where id = 'pesca_milagrosa';

update public.app_config
   set value = jsonb_set(value, '{pesca_milagrosa}',
     '{"puntos": {"pez": 10, "pez_grande": 30, "pez_dorado": 60, "espiga": 10, "talento": 50},
       "tope_min": {"pez": 30, "pez_grande": 12, "pez_dorado": 8}}'::jsonb)
 where key = 'puntaje';
