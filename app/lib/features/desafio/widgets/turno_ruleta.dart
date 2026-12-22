// ¡A girar! en un desafío: la ruleta que gira antes de cada pregunta y las
// tarjetas (categorías ganadas) de los dos.
part of '../turno_screen.dart';

/// Ángulo de la ruleta para que caiga en la categoría [id], después de dar
/// varias vueltas desde [desde] (con un poco de azar dentro de su porción).
double anguloPara(String? id, double desde, math.Random azar) {
  final cats = RouletteCategory.all;
  final i = math.max(0, cats.indexWhere((c) => c.id == id));
  final porcion = RouletteWheel.slice;
  // categoryAt mira (-ángulo) dentro de cada porción.
  final deseado = (i + 0.5 + (azar.nextDouble() - 0.5) * 0.6) * porcion;
  var a = -deseado;
  final minimo = desde + 5 * 2 * math.pi;
  while (a < minimo) {
    a += 2 * math.pi;
  }
  return a;
}

/// Antes de cada pregunta: las tarjetas de los dos, la ruleta y «¡Girar!».
class _Ruleta extends StatelessWidget {
  const _Ruleta({
    required this.angulo,
    required this.mias,
    required this.suyas,
    required this.otroNombre,
    required this.girando,
    required this.cayo,
    required this.onGirar,
  });

  final double angulo;
  final Set<String> mias;
  final Set<String> suyas;
  final String otroNombre;
  final bool girando;

  /// Donde cayó (se muestra al parar).
  final RouletteCategory? cayo;
  final VoidCallback onGirar;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return LayoutBuilder(
      builder: (context, box) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: playful ? PlayfulColors.outline : AppColors.goldSoft,
                width: playful ? 3 : 1,
              ),
            ),
            child: Column(
              children: [
                TarjetasRuleta(
                  nombre: Interfaz.t('desafio.turno_ruleta.tu', 'Tú'),
                  ganadas: mias,
                ),
                const SizedBox(height: 8),
                TarjetasRuleta(nombre: otroNombre, ganadas: suyas),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: RouletteWheel(
              angle: angulo,
              done: mias,
              size: math.min(box.maxWidth * 0.85, 330),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 34,
            child: cayo == null
                ? const SizedBox()
                : SceneText(cayo!.name, fontSize: 26),
          ),
          const SizedBox(height: 12),
          AppButton(
            id: 'desafio.turno_ruleta.girar',
            label: Interfaz.t('desafio.turno_ruleta.girar_2', '¡Girar!'),
            color: PlayfulColors.green,
            onPressed: girando ? null : onGirar,
          ),
          const SizedBox(height: 10),
          TextoUnaLinea(
            Interfaz.t(
              'desafio.turno_ruleta.acierta_y_sigues_si_fallas_le_toca',
              'Aciertas: tarjeta y sigues. Fallas: le toca al otro.',
            ),
            estilo: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
