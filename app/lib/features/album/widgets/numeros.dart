// Álbum: página de números y visor de fichas.
part of '../album_screen.dart';

class _PaginaNumeros extends StatelessWidget {
  const _PaginaNumeros({
    required this.personajes,
    required this.totalPersonajes,
    required this.accesorios,
    required this.totalAccesorios,
    required this.totalParadas,
    required this.estilo,
  });

  final int personajes;
  final int totalPersonajes;
  final int accesorios;
  final int totalAccesorios;
  final int totalParadas;
  final _Estilo estilo;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final names = app.config.economy;
    final color = estilo.ninos ? estilo.texto : AppColors.gold;
    Widget ic(IconData i) => Icon(i, color: color);
    final rows = <(Widget, String, String)>[
      (
        ic(Icons.trending_up_rounded),
        Interfaz.t('album.numeros.nivel', 'Nivel'),
        '${app.level.level}',
      ),
      (
        const PasosIcon(),
        Interfaz.t('album.numeros.pasos', 'Pasos'),
        '${app.steps}',
      ),
      (const EspigaIcon(), names.food, '${app.espigas}'),
      (const TalentoIcon(), names.coins, '${app.talentos}'),
      (
        const LamparaIcon(),
        Interfaz.t('album.numeros.lamparas', 'Lámparas'),
        '${app.lamps}',
      ),
      (
        const EstrellaIcon(),
        Interfaz.t('album.numeros.paradas_del_mapa', 'Paradas del mapa'),
        Interfaz.f('album.numeros.de', '{1} de {2}', [
          app.stopsDone,
          totalParadas,
        ]),
      ),
      (
        ic(Icons.people_alt_rounded),
        Interfaz.t('album.numeros.personajes', 'Personajes'),
        Interfaz.f('album.numeros.de_2', '{1} de {2}', [
          personajes,
          totalPersonajes,
        ]),
      ),
      (
        ic(Icons.checkroom_rounded),
        Interfaz.t('album.numeros.accesorios', 'Accesorios'),
        Interfaz.f('album.numeros.de_3', '{1} de {2}', [
          accesorios,
          totalAccesorios,
        ]),
      ),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final (i, (icon, label, value)) in rows.indexed)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: estilo.figurita(i),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: estilo.ninos
                    ? PlayfulColors.outline
                    : AppColors.goldSoft,
                width: estilo.ninos ? 2 : 1.5,
              ),
            ),
            child: Row(
              children: [
                SizedBox.square(dimension: 24, child: icon),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: estilo.texto,
                    ),
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    color: estilo.texto,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Lo que muestra una ficha (personaje o accesorio).
class _Ficha {
  const _Ficha(this.imagen, this.nombre, this.texto, this.cita);

  final String imagen;
  final String nombre;
  final String texto;
  final String? cita;
}

/// Ficha abierta con el diseño de los avisos del juego: dibujo grande en su
/// recuadro, nombre, cita y su historia. Con las flechas (o deslizando) se
/// pasa a la anterior o a la siguiente sin cerrar.
class _VisorFichas extends StatefulWidget {
  const _VisorFichas({
    required this.fichas,
    required this.inicial,
    required this.estilo,
    required this.tab,
  });

  final List<_Ficha> fichas;
  final int inicial;
  final _Estilo estilo;
  final int tab;

  @override
  State<_VisorFichas> createState() => _VisorFichasState();
}

class _VisorFichasState extends State<_VisorFichas> {
  late int _i = widget.inicial;
  late final PageController _c = PageController(initialPage: widget.inicial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ir(int i) => _c.animateToPage(
    i,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    final e = widget.estilo;
    final n = widget.fichas.length;
    final acento = e.acento(widget.tab);
    Widget redondo(IconData icon, VoidCallback? onTap, {double size = 52}) {
      final activo = onTap != null;
      return Material(
        color: activo
            ? (e.ninos ? acento : AppColors.gold)
            : const Color(0xFFF1EEE7),
        shape: CircleBorder(
          side: e.ninos
              ? BorderSide(
                  color: activo
                      ? PlayfulColors.outline
                      : const Color(0xFFD6CFC2),
                  width: 2.5,
                )
              : BorderSide.none,
        ),
        child: BotonServidor(
          id: 'album.numeros.toque_toque',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: size,
              height: size,
              child: Icon(
                icon,
                size: size * 0.6,
                color: activo
                    ? e.sobreAcento(widget.tab)
                    : const Color(0xFFBDB8AD),
              ),
            ),
          ),
        ),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 640),
        decoration: gameCardDecoration(e.ninos),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 0),
              child: Row(
                children: [
                  Text(
                    Interfaz.f('album.numeros.de_4', '{1} de {2}', [_i + 1, n]),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: e.textoSuave,
                    ),
                  ),
                  const Spacer(),
                  redondo(
                    Icons.close_rounded,
                    () => Navigator.of(context).pop(),
                    size: 40,
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _c,
                onPageChanged: (i) => setState(() => _i = i),
                children: [
                  for (final f in widget.fichas)
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                      child: Column(
                        children: [
                          Container(
                            height: 220,
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: e.figurita(widget.tab),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: e.ninos
                                    ? PlayfulColors.outline
                                    : AppColors.goldSoft,
                                width: e.ninos ? 2.5 : 1.5,
                              ),
                            ),
                            child: GameImage(f.imagen),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            f.nombre,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              color: e.texto,
                            ),
                          ),
                          if (f.cita != null) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: e.ninos
                                    ? PlayfulColors.yellow
                                    : AppColors.goldSoft,
                                borderRadius: BorderRadius.circular(12),
                                border: e.ninos
                                    ? Border.all(
                                        color: PlayfulColors.outline,
                                        width: 2,
                                      )
                                    : null,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.menu_book_rounded,
                                    size: 16,
                                    color: e.texto,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    f.cita!,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: e.texto,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Text(
                            f.texto,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: e.texto,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
              child: Row(
                children: [
                  redondo(
                    Icons.chevron_left_rounded,
                    _i > 0 ? () => _ir(_i - 1) : null,
                  ),
                  const Spacer(),
                  redondo(
                    Icons.chevron_right_rounded,
                    _i < n - 1 ? () => _ir(_i + 1) : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
