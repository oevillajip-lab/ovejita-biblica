// Inicio: los destinos que la app conoce por su nombre. El servidor
// (assets/diseno/diseno.json) decide dónde va cada uno y cómo se ve.
part of '../home_screen.dart';

/// Un lugar al que lleva un botón.
class _Destino {
  const _Destino({
    required this.titulo,
    required this.color,
    required this.accion,
    this.icono,
    this.imagen,
    this.globo = 0,
  }) : assert(icono != null || imagen != null);

  final String titulo;
  final Color color;
  final VoidCallback accion;
  final IconData? icono;

  /// Dibujo del juego en lugar del ícono.
  final String? imagen;
  final int globo;

  /// Con lo que mande el servidor para este botón encima.
  _Destino con(BotonDiseno? d) => d == null
      ? this
      : _Destino(
          titulo: d.titulo ?? titulo,
          color: d.color ?? color,
          accion: accion,
          icono: icono,
          imagen: d.imagen ?? imagen,
          globo: globo,
        );
}

extension _HomeDestinos on _HomeScreenState {
  /// El destino [id] (null si la app no lo conoce: se saltea).
  _Destino? _destino(String id) {
    final state = widget.state;
    final d = switch (id) {
      'armario' => _Destino(
        titulo: 'Armario',
        icono: Icons.checkroom_rounded,
        color: PlayfulColors.purple,
        accion: () => _open(const WardrobeScreen()),
      ),
      'gestos' => _Destino(
        titulo: 'Gestos',
        icono: Icons.mood_rounded,
        color: PlayfulColors.orange,
        accion: _showMoods,
      ),
      'rebano' => _Destino(
        titulo: 'Rebaño',
        imagen: 'assets/rebanos/rango-1.png',
        color: PlayfulColors.green,
        globo: _sinLeer.globoRebano,
        accion: () => _open(const RebanoScreen(), recursos: false),
      ),
      'tesoros' => _tesoros(),
      'album' => _Destino(
        titulo: 'Álbum',
        icono: Icons.auto_stories_rounded,
        color: PlayfulColors.blue,
        accion: () => _open(const AlbumScreen()),
      ),
      'historias' => _Destino(
        titulo: 'Historias',
        icono: Icons.movie_filter_rounded,
        color: PlayfulColors.green,
        accion: () => _open(const StoryPickerScreen()),
      ),
      'biblia' => _Destino(
        titulo: 'Biblia',
        icono: Icons.menu_book_rounded,
        color: PlayfulColors.yellow,
        accion: () => _open(const BibleScreen(), recursos: false),
      ),
      'amigos' => _Destino(
        titulo: 'Amigos',
        icono: Icons.groups_rounded,
        color: PlayfulColors.blue,
        globo: _sinLeer.globoAmigos,
        accion: () => _open(const PlayersScreen(), recursos: false),
      ),
      'desafios' => _Destino(
        titulo: 'Desafíos',
        icono: Icons.sports_kabaddi_rounded,
        color: PlayfulColors.red,
        globo: _sinLeer.desafios,
        accion: () => _open(const DesafiosScreen(), recursos: false),
      ),
      'jugar' => _Destino(
        titulo: '¡Jugar!',
        icono: Icons.play_arrow_rounded,
        color: PlayfulColors.orange,
        globo: _misionSecreta,
        accion: _abrirJugar,
      ),
      'aventura' => _Destino(
        titulo: 'Aventura',
        icono: Icons.map_rounded,
        color: PlayfulColors.orange,
        globo: _misionSecreta,
        accion: () => _open(const WorldMapScreen()),
      ),
      'misiones' => _Destino(
        titulo: 'Misiones',
        icono: Icons.flag_rounded,
        color: PlayfulColors.orange,
        globo: _claimable,
        accion: _abrirMisiones,
      ),
      'logros' => _Destino(
        titulo: 'Logros',
        icono: Icons.emoji_events_rounded,
        color: PlayfulColors.purple,
        accion: () => _open(const AchievementsScreen(), recursos: false),
      ),
      'avisos' => _Destino(
        titulo: 'Avisos',
        icono: Icons.notifications_rounded,
        color: PlayfulColors.yellow,
        globo: _avisos,
        accion: () => _open(const AvisosScreen(), recursos: false),
      ),
      'perfil' => _Destino(
        titulo: 'Perfil',
        icono: Icons.person_rounded,
        color: PlayfulColors.blue,
        accion: () => _open(ProfileScreen(state: state), recursos: false),
      ),
      'temas' => _Destino(
        titulo: 'Temas',
        icono: Icons.palette_rounded,
        color: PlayfulColors.purple,
        accion: () => _open(const TemasScreen(), recursos: false),
      ),
      'ajustes' => _Destino(
        titulo: 'Ajustes',
        icono: Icons.settings_rounded,
        color: PlayfulColors.blue,
        accion: () => _open(SettingsScreen(state: state), recursos: false),
      ),
      _ => null,
    };
    final b = DisenoDatos.instancia.value.botones[id];
    if (b != null && b.oculto) return null;
    // Botón propio del servidor: un id nuevo con su título, dibujo y a dónde
    // lleva (no puede llevar a sí mismo).
    if (d == null) {
      final accion = b?.accion;
      if (b == null || accion == null || accion == id) return null;
      return _Destino(
        titulo: b.titulo ?? '',
        color: b.color ?? PlayfulColors.blue,
        icono: b.imagen == null ? Icons.star_rounded : null,
        imagen: b.imagen,
        accion: () => unawaited(_irA(accion)),
      );
    }
    final accion = b?.accion;
    final conDiseno = d.con(b);
    // El servidor cambia a dónde lleva un botón conocido.
    return accion == null || accion == id
        ? conDiseno
        : _Destino(
            titulo: conDiseno.titulo,
            color: conDiseno.color,
            icono: conDiseno.icono,
            imagen: conDiseno.imagen,
            globo: conDiseno.globo,
            accion: () => unawaited(_irA(accion)),
          );
  }

  /// Tesoros: el estante del jugador como botón (el dibujo de su estante
  /// más caro). Sin estante, explica qué es y lleva a la tienda.
  _Destino _tesoros() {
    final state = widget.state;
    final catalog = AccessoryCatalog.cached;
    final propios = catalog == null
        ? const <Accessory>[]
        : Estantes.propios(catalog, state.ownedAccessories);
    return _Destino(
      titulo: 'Tesoros',
      icono: propios.isEmpty ? Icons.auto_awesome_rounded : null,
      imagen: propios.lastOrNull?.icono,
      color: PlayfulColors.yellow,
      accion: () => unawaited(_abrirTesoros(propios)),
    );
  }

  Future<void> _abrirTesoros(List<Accessory> propios) async {
    final mascot = widget.state.mascot;
    if (propios.isEmpty || mascot == null) {
      final ir = await showGameDialog(
        context,
        title: 'Tus tesoros',
        message:
            'Los tesoros que ganas se guardan en tus cajones. Para que tus '
            'amigos los vean, consigue un estante en la tienda y ponlos '
            'ahí.',
        confirmLabel: 'Ir a la tienda',
        cancelLabel: 'Ahora no',
      );
      if (ir && mounted) await _open(const TiendaScreen());
      return;
    }
    if (!mounted) return;
    await abrirEstante(
      context,
      estantes: propios,
      puestos: mascot.equippedAccessories,
      editable: true,
    );
  }

  /// Los destinos de una lista del diseño (los que la app no conoce se
  /// saltean, para que un archivo nuevo no rompa una app vieja).
  List<(String, _Destino)> _destinos(List<String> ids) => [
    for (final id in ids)
      if (_destino(id) case final d?) (id, d),
  ];

  /// «!» si hay una misión secreta activa en la Aventura.
  int get _misionSecreta =>
      EventosServidor.instancia.misiones.isEmpty ? 0 : GloboAviso.alerta;

  /// La barra de abajo armada desde el diseño.
  Widget _barraAbajo() {
    final ninos = AppStyleData.of(context).isPlayful;
    return BarraAbajo(
      botones: [
        for (final (id, d) in _destinos(DisenoDatos.instancia.value.barra))
          BotonBarra(
            titulo: d.titulo,
            color: d.color,
            globo: d.globo,
            destacado: id == 'jugar',
            alTocar: d.accion,
            icono: _dibujo(
              d,
              tamano: id == 'jugar' ? 34 : 26,
              color: ninos
                  ? Colors.white
                  : (id == 'jugar'
                        ? AppColors.textPrimary
                        : AppColors.textSecondary),
            ),
          ),
      ],
    );
  }

  /// El ícono o la imagen de un destino.
  Widget _dibujo(_Destino d, {required double tamano, required Color color}) {
    final imagen = d.imagen;
    if (imagen != null) {
      return SizedBox.square(dimension: tamano, child: GameImage(imagen));
    }
    return Icon(d.icono, size: tamano, color: color);
  }
}
