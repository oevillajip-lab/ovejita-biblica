part of '../bloques_game.dart';

/// Piedra de cada forma: imagen y tinte.
const _looks = <(String, Color?)>[
  ('lab-pared', null),
  ('plat-piedra', null),
  ('lab-jeroglifico', null),
  ('lab-pared', Color(0xFFB0BEC5)),
  ('lab-piso2', null),
  ('lab-pared', Color(0xFFFFCC80)),
  ('plat-piedra', Color(0xFFD7CCC8)),
];

const _shapes = <List<(int, int)>>[
  [(0, 0), (1, 0), (2, 0), (3, 0)],
  [(0, 0), (1, 0), (0, 1), (1, 1)],
  [(0, 0), (1, 0), (2, 0), (1, 1)],
  [(0, 0), (0, 1), (1, 1), (2, 1)],
  [(2, 0), (0, 1), (1, 1), (2, 1)],
  [(1, 0), (2, 0), (0, 1), (1, 1)],
  [(0, 0), (1, 0), (1, 1), (2, 1)],
];

/// Un número por edad de juegos.json → bloques (o el de fábrica).
double _ajuste(String clave, int edad, double defecto) {
  final v = JuegosDatos.mapa('bloques')[clave];
  if (v is List && v.isNotEmpty) {
    final x = v[edad.clamp(0, v.length - 1)];
    if (x is num) return x.toDouble();
  }
  return v is num ? v.toDouble() : defecto;
}

/// La presentación del juego (historia y cómo se juega).
Widget _introduccion(int lvl, VoidCallback alEmpezar) => GameIntro(
  title: Interfaz.t(
    'bloques.bloques_game.el_muro_de_nehemias',
    'El muro de Nehemías',
  ),
  reference: Interfaz.t(
    'bloques.bloques_game.nehemias_2_17_18_6_15',
    'Nehemías 2:17-18; 6:15',
  ),
  story: Interfaz.t(
    'bloques.bloques_game.los_muros_de_jerusalen_estaban_caidos',
    'Los muros de Jerusalén estaban caídos. Nehemías oró y animó a todos: «¡Levantémonos y edifiquemos!». Trabajando juntos, terminaron el muro en 52 días. ¡Acomoda las piedras!',
  ),
  background: '$mundo/fondo-muro.jpg',
  level: lvl,
  tips: [
    (
      Icons.swipe_rounded,
      Interfaz.t(
        'bloques.bloques_game.arrastra_el_dedo_a_los_costados',
        'Arrastra el dedo a los costados para mover la piedra.',
      ),
    ),
    (
      Icons.touch_app_rounded,
      Interfaz.t(
        'bloques.bloques_game.toca_la_pantalla_o_el_boton',
        'Toca la pantalla o el botón para girarla.',
      ),
    ),
    (
      Icons.south_rounded,
      Interfaz.t(
        'bloques.bloques_game.desliza_rapido_hacia_abajo_para_soltarla',
        'Desliza rápido hacia abajo para soltarla.',
      ),
    ),
    (
      Icons.view_week_rounded,
      Interfaz.t(
        'bloques.bloques_game.completa_filas_para_levantar_el_muro',
        'Completa filas para levantar el muro.',
      ),
    ),
  ],
  onStart: alEmpezar,
);

/// La pieza que viene, chiquita, en su cajita.
class _Siguiente extends StatelessWidget {
  const _Siguiente({required this.forma, required this.pieza});

  final List<(int, int)> forma;
  final Widget pieza;

  @override
  Widget build(BuildContext context) {
    final ancho = forma.map((c) => c.$1).reduce(math.max) + 1;
    final alto = forma.map((c) => c.$2).reduce(math.max) + 1;
    const lado = 13.0;
    return Container(
      width: 84,
      height: 54,
      padding: const EdgeInsets.fromLTRB(6, 3, 6, 4),
      decoration: BoxDecoration(
        color: const Color(0xEEFFFBF0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF5D4037), width: 2),
      ),
      child: Column(
        children: [
          Text(
            Interfaz.t('bloques.bloques_game.siguiente', 'Sigue'),
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: Color(0xFF3E2723),
            ),
          ),
          Expanded(
            child: Center(
              child: SizedBox(
                width: ancho * lado,
                height: alto * lado,
                child: Stack(
                  children: [
                    for (final (x, y) in forma)
                      Positioned(
                        left: x * lado,
                        top: y * lado,
                        width: lado,
                        height: lado,
                        child: pieza,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// «Meta: 3/5 filas» con una barrita que se llena.
class _Meta extends StatelessWidget {
  const _Meta({required this.hechas, required this.meta});

  final int hechas;
  final int meta;

  @override
  Widget build(BuildContext context) => Container(
    width: 132,
    padding: const EdgeInsets.fromLTRB(10, 5, 10, 7),
    decoration: BoxDecoration(
      color: const Color(0xEEFFFBF0),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF5D4037), width: 2),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            Interfaz.f(
              'bloques.bloques_game.meta_filas',
              'Meta: {1}/{2} filas',
              [math.min(hechas, meta), meta],
            ),
            maxLines: 1,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Color(0xFF3E2723),
            ),
          ),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: meta == 0 ? 0 : (hechas / meta).clamp(0.0, 1.0),
            minHeight: 7,
            backgroundColor: const Color(0xFFE6DCCB),
            color: const Color(0xFF43A047),
          ),
        ),
      ],
    ),
  );
}
