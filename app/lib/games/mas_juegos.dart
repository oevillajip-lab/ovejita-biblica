import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/modules/game_module.dart';
import '../core/profile/age_group.dart';
import '../core/ui/economy_icons.dart';
import '../core/ui/game_dialog.dart';
import 'bloques/bloques_game.dart';
import 'figura/figura_game.dart';
import 'encuentra/encuentra_game.dart';
import 'comun/game_kit.dart';
import 'honda/honda_game.dart';
import 'laberinto/laberinto_game.dart';
import 'rebano/rebano_game.dart';
import 'salta/salta_game.dart';
import 'viajera/viajera_game.dart';
import 'aventura/aventura_game.dart';
import 'comun/pantalla_horizontal.dart';
import '../core/content/juegos_datos.dart';
import 'comun/minigame_shell.dart';
import '../core/app_state.dart';
import '../core/interfaz/boton_servidor.dart';
import '../core/interfaz/interfaz.dart';

/// 0: 3 a 6 años · 1: 7 a 11 · 2: jóvenes · 3: adultos.
int gameLevel(AgeGroup a) => switch (a) {
  AgeGroup.kids3to6 => 0,
  AgeGroup.kids7to11 => 1,
  AgeGroup.teens12to17 => 2,
  AgeGroup.adults => 3,
};

/// Minijuego con niveles sin fin guardados en el servidor.
class LevelGameModule extends GameModule {
  const LevelGameModule({
    required this.id,
    required this.displayName,
    required this.description,
    required this.build,
    this.cover,
    this.shop = false,
    this.horizontal = false,
  });

  @override
  final String id;
  @override
  final String displayName;
  final String description;

  /// Dibujo de la tarjeta (en assets/juegos).
  final String? cover;
  final bool shop;

  /// Se juega solo acostado: la pantalla gira sola al entrar.
  final bool horizontal;
  final Widget Function(int ageLevel, GameRun run) build;

  @override
  String get iconAsset => 'icono-memoria.svg';

  @override
  Set<AgeGroup> get supportedAgeGroups => AgeGroup.values.toSet();

  @override
  Widget buildScreen(
    BuildContext context, {
    Map<String, dynamic> config = const {},
  }) {
    final age = gameLevel(AppScope.of(context).ageGroup);
    final pantalla = MinigameShell(
      title: displayName,
      description: description,
      gameId: id,
      shop: shop ? _StoneShop(game: id) : null,
      portada: cover,
      runBuilder: (context, run) => build(age, run),
      pantallaCompleta: horizontal,
    );
    return horizontal ? PantallaHorizontal(child: pantalla) : pantalla;
  }
}

/// Tienda de la honda: piedra más grande y fuerte, pagando Talentos.
class _StoneShop extends StatefulWidget {
  const _StoneShop({required this.game});
  final String game;

  @override
  State<_StoneShop> createState() => _StoneShopState();
}

class _StoneShopState extends State<_StoneShop> {
  bool _busy = false;

  Future<void> _mejorar() async {
    final app = AppScope.of(context);
    setState(() => _busy = true);
    final err = await app.buyUpgrade(widget.game, 'piedra');
    if (!mounted) return;
    setState(() => _busy = false);
    showGameToast(
      context,
      err ??
          Interfaz.t(
            'mas_juegos.tu_piedra_es_mas_fuerte',
            '¡Tu piedra es más fuerte!',
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final tier = app.minigameUpgrades(widget.game)['piedra'] ?? 0;
    final tienda = (app.minigameShop[widget.game] as Map?) ?? const {};
    // Por niveles (minigames.shop.honda.piedra_niveles): sin techo fijo,
    // hasta el nivel al que llegó en el juego. La piedra nivel N es la
    // pensada para el nivel N.
    final niveles = tienda['piedra_niveles'];
    final piedra = tier + 1;
    final nivelJuego = app.minigameLevel(widget.game);
    final int? precio;
    final int? falta;
    if (niveles is Map) {
      final sobre = (niveles['sobre_nivel'] as num?)?.toInt() ?? 0;
      final puede = tier + 2 <= nivelJuego + sobre;
      precio = puede
          ? ((niveles['base'] as num?)?.toInt() ?? 15) +
                ((niveles['suba'] as num?)?.toInt() ?? 10) * tier
          : null;
      falta = puede ? null : tier + 2 - sobre;
    } else {
      final lista = tienda['piedra'] is List
          ? tienda['piedra'] as List
          : const [];
      precio = tier < lista.length ? (lista[tier] as num).toInt() : null;
      falta = null;
    }
    final floja = piedra < nivelJuego;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xF2FFFBF0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: floja ? const Color(0xFFE65100) : const Color(0xFF5D4037),
          width: floja ? 3 : 2,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: SizedBox(
                width: 22.0 + math.min(tier, 4) * 6,
                height: 22.0 + math.min(tier, 4) * 6,
                child: spr('ovi-piedra', dir: 'assets/juegos/honda'),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  Interfaz.f('mas_juegos.piedra_nivel', 'Piedra nivel {1}', [
                    piedra,
                  ]),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF3E2723),
                  ),
                ),
                Text(
                  floja
                      ? Interfaz.f(
                          'mas_juegos.piedra_floja',
                          'Floja para el nivel {1}: conviene nivel {1}.',
                          [nivelJuego],
                        )
                      : (falta != null
                            ? Interfaz.f(
                                'mas_juegos.piedra_llega_al_nivel',
                                'Llega al nivel {1} para mejorarla.',
                                [falta],
                              )
                            : Interfaz.t(
                                'mas_juegos.piedra_lista',
                                'Lista para tu nivel.',
                              )),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: floja
                        ? const Color(0xFFE65100)
                        : const Color(0xFF6D4C41),
                  ),
                ),
              ],
            ),
          ),
          if (precio != null)
            BotonServidor(
              id: 'games.mas_juegos.boton',
              child: FilledButton(
                onPressed: _busy ? null : _mejorar,
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFF9A825),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.arrow_upward_rounded,
                      size: 18,
                      color: Color(0xFF3E2723),
                    ),
                    Text(
                      '$precio',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const TalentoIcon(size: 20),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Getter y no `final`: un `final` de nivel superior se calcula una sola
/// vez y queda cacheado, así que los nombres que el servidor cambie no se
/// verían hasta reabrir la app.
List<GameModule> get masJuegos => <GameModule>[
  LevelGameModule(
    id: 'honda',
    displayName: Interfaz.t(
      'mas_juegos.la_honda_de_david',
      'La honda de David',
    ),
    cover: 'iconos/honda.png',
    description: Interfaz.t(
      'mas_juegos.derriba_a_goliat_con_tu_honda',
      'Derriba a Goliat con tu honda. Mejora tu piedra con Talentos.',
    ),
    shop: true,
    build: (a, run) => HondaGame(
      level: a,
      startLevel: run.level,
      stoneTier: run.upgrades['piedra'] ?? 0,
      lampara: run.lampara,
      onFinish: (_) {},
      onRun: run.finish,
    ),
  ),
  LevelGameModule(
    id: 'figura',
    cover: 'iconos/figura.png',
    displayName: Interfaz.t('mas_juegos.arma_la_figura', 'Arma la figura'),
    description: Interfaz.t(
      'mas_juegos.las_piezas_pasan_rapido_toca_justo',
      'Las piezas pasan rápido: toca justo y arma personajes y animales.',
    ),
    build: (a, run) =>
        FiguraGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
  LevelGameModule(
    id: 'rebano',
    cover: 'iconos/rebano.png',
    displayName: Interfaz.t('mas_juegos.junta_tu_rebano', 'Junta tu rebaño'),
    description: Interfaz.t(
      'mas_juegos.busca_a_las_ovejas_perdidas_y',
      'Busca a las ovejas perdidas y llévalas al corral.',
    ),
    build: (a, run) => RebanoGame(
      ageLevel: a,
      startLevel: run.level,
      onRun: run.finish,
      lampara: run.lampara,
    ),
  ),
  LevelGameModule(
    id: 'viajera',
    cover: 'iconos/viajera.png',
    displayName: Interfaz.t(
      'mas_juegos.la_ovejita_viajera',
      'La ovejita viajera',
    ),
    description: Interfaz.t(
      'mas_juegos.salta_pozos_tunas_y_zorritos_hasta',
      'Salta pozos, tunas y zorritos hasta la carpa del pastor.',
    ),
    // La gran aventura (plataformas, de Génesis a Apocalipsis) reemplaza a
    // la viajera de antes; con juegos.json → aventura.activa = false vuelve
    // la de antes sin compilar.
    horizontal: JuegosDatos.mapa('aventura')['activa'] != false,
    build: (a, run) => JuegosDatos.mapa('aventura')['activa'] == false
        ? ViajeraGame(ageLevel: a, startLevel: run.level, onRun: run.finish)
        : AventuraGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
  LevelGameModule(
    id: 'salta',
    cover: 'iconos/salta.png',
    displayName: Interfaz.t('mas_juegos.salta', '¡Salta!'),
    description: Interfaz.t(
      'mas_juegos.sube_de_nube_en_nube_hasta',
      'Sube de nube en nube hasta la cima del monte.',
    ),
    build: (a, run) =>
        SaltaGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
  LevelGameModule(
    id: 'bloques',
    cover: 'iconos/bloques.png',
    displayName: Interfaz.t(
      'mas_juegos.bloques_del_templo',
      'Bloques del templo',
    ),
    description: Interfaz.t(
      'mas_juegos.acomoda_las_piedras_y_levanta_el',
      'Acomoda las piedras y levanta el muro de Nehemías.',
    ),
    build: (a, run) => BloquesGame(
      level: a,
      startLevel: run.level,
      showIntro: true,
      onFinish: (_) {},
      onRun: run.finish,
    ),
  ),
  LevelGameModule(
    id: 'encuentra',
    cover: 'iconos/encuentra.png',
    displayName: Interfaz.t(
      'mas_juegos.donde_esta_la_ovejita',
      '¿Dónde está la ovejita?',
    ),
    description: Interfaz.t(
      'mas_juegos.busca_a_tu_ovejita_escondida_en',
      'Busca a tu ovejita escondida en cada escena.',
    ),
    build: (a, run) =>
        EncuentraGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
  LevelGameModule(
    id: 'laberinto',
    cover: 'iconos/laberinto.png',
    displayName: Interfaz.t('mas_juegos.el_laberinto', 'El laberinto'),
    description: Interfaz.t(
      'mas_juegos.sal_de_egipto_antes_de_que',
      'Sal de Egipto antes de que te alcance el carro.',
    ),
    build: (a, run) =>
        LaberintoGame(ageLevel: a, startLevel: run.level, onRun: run.finish),
  ),
];
