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
    this.apagado = false,
  }) : assert(icono != null || imagen != null);

  /// Necesita conexión y ahora no hay (o es mala): se ve en gris y solo
  /// avisa.
  final bool apagado;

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
          apagado: apagado,
        );

  /// El mismo botón, apagado: al tocarlo solo avisa.
  _Destino sinConexion(VoidCallback avisar) => _Destino(
    titulo: titulo,
    color: color,
    accion: avisar,
    icono: icono,
    imagen: imagen,
    globo: globo,
    apagado: true,
  );
}

extension _HomeDestinos on _HomeScreenState {
  /// Botón apagado por falta de conexión: antes de avisar se prueba la
  /// conexión de verdad; si estaba, se abre como siempre.
  Future<void> _probarYAbrir(VoidCallback abrir) async {
    final hay = await widget.state.enLinea();
    if (!mounted) return;
    hay ? abrir() : SoloEnLinea.avisar(context);
  }

  /// El destino [id] (null si la app no lo conoce: se saltea).
  _Destino? _destino(String id) {
    final state = widget.state;
    final d = switch (id) {
      'armario' => _Destino(
        titulo: Interfaz.t('home.destinos.armario', 'Armario'),
        icono: Icons.checkroom_rounded,
        color: PlayfulColors.purple,
        accion: () => _open(const WardrobeScreen()),
      ),
      'gestos' => _Destino(
        titulo: Interfaz.t('home.destinos.gestos', 'Gestos'),
        icono: Icons.mood_rounded,
        color: PlayfulColors.orange,
        accion: _showMoods,
      ),
      'rebano' => _Destino(
        titulo: Interfaz.t('home.destinos.rebano', 'Rebaño'),
        imagen: 'assets/rebanos/rango-1.png',
        color: PlayfulColors.green,
        globo: _sinLeer.globoRebano,
        accion: () => _open(const RebanoScreen(), recursos: false),
      ),
      'tesoros' => _tesoros(),
      'album' => _Destino(
        titulo: Interfaz.t('home.destinos.album', 'Álbum'),
        icono: Icons.auto_stories_rounded,
        color: PlayfulColors.blue,
        accion: () => _open(const AlbumScreen()),
      ),
      'historias' => _Destino(
        titulo: Interfaz.t('home.destinos.historias', 'Historias'),
        icono: Icons.movie_filter_rounded,
        color: PlayfulColors.green,
        accion: () => _open(const StoryPickerScreen()),
      ),
      'biblia' => _Destino(
        titulo: Interfaz.t('home.destinos.biblia', 'Biblia'),
        icono: Icons.menu_book_rounded,
        color: PlayfulColors.yellow,
        accion: () => _open(const BibleScreen(), recursos: false),
      ),
      'amigos' => _Destino(
        titulo: Interfaz.t('home.destinos.amigos', 'Amigos'),
        icono: Icons.groups_rounded,
        color: PlayfulColors.blue,
        globo: _sinLeer.globoAmigos,
        accion: () => _open(const PlayersScreen(), recursos: false),
      ),
      'desafios' => _Destino(
        titulo: Interfaz.t('home.destinos.desafios', 'Desafíos'),
        icono: Icons.sports_kabaddi_rounded,
        color: PlayfulColors.red,
        globo: _sinLeer.desafios,
        accion: () => _open(const DesafiosScreen(), recursos: false),
      ),
      'jugar' => _Destino(
        titulo: Interfaz.t('home.destinos.jugar', '¡Jugar!'),
        icono: Icons.play_arrow_rounded,
        color: PlayfulColors.orange,
        globo: _misionSecreta,
        accion: _abrirJugar,
      ),
      'aventura' => _Destino(
        titulo: Interfaz.t('home.destinos.aventura', 'Aventura'),
        icono: Icons.map_rounded,
        color: PlayfulColors.orange,
        globo: _misionSecreta,
        accion: () => _open(const WorldMapScreen()),
      ),
      'misiones' => _Destino(
        titulo: Interfaz.t('home.destinos.misiones', 'Misiones'),
        icono: Icons.flag_rounded,
        color: PlayfulColors.orange,
        globo: _claimable,
        accion: _abrirMisiones,
      ),
      'logros' => _Destino(
        titulo: Interfaz.t('home.destinos.logros', 'Logros'),
        icono: Icons.emoji_events_rounded,
        color: PlayfulColors.purple,
        accion: () => _open(const AchievementsScreen(), recursos: false),
      ),
      'retos' => _Destino(
        titulo: Interfaz.t('home.destinos.retos', 'Retos'),
        icono: Icons.flag_rounded,
        color: PlayfulColors.orange,
        accion: () => _open(const RetosScreen(), recursos: false),
      ),
      'avisos' => _Destino(
        titulo: Interfaz.t('home.destinos.avisos', 'Avisos'),
        icono: Icons.notifications_rounded,
        color: PlayfulColors.yellow,
        globo: _avisos,
        accion: () => _open(const AvisosScreen(), recursos: false),
      ),
      'perfil' => _Destino(
        titulo: Interfaz.t('home.destinos.perfil', 'Perfil'),
        icono: Icons.person_rounded,
        color: PlayfulColors.blue,
        accion: () => _open(ProfileScreen(state: state), recursos: false),
      ),
      'temas' => _Destino(
        titulo: Interfaz.t('home.destinos.temas', 'Temas'),
        icono: Icons.palette_rounded,
        color: PlayfulColors.purple,
        accion: () => _open(const TemasScreen(), recursos: false),
      ),
      'ajustes' => _Destino(
        titulo: Interfaz.t('home.destinos.ajustes', 'Ajustes'),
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
      titulo: Interfaz.t('home.destinos.tesoros', 'Tesoros'),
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
        title: Interfaz.t('home.destinos.tus_tesoros', 'Tus tesoros'),
        message: Interfaz.t(
          'home.destinos.los_tesoros_que_ganas_se_gua',
          'Los tesoros que ganas se guardan en tus cajones. Para que tus amigos los vean, consigue un estante en la tienda y ponlos ahí.',
        ),
        confirmLabel: Interfaz.t(
          'home.destinos.ir_a_la_tienda',
          'Ir a la tienda',
        ),
        cancelLabel: Interfaz.t('home.destinos.ahora_no', 'Ahora no'),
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
      if (_destino(id) case final d?)
        (
          id,
          // Liga, desafíos, rebaño, amigos: sin buena conexión, apagados.
          widget.state.offline && SoloEnLinea.necesita(id)
              ? d.sinConexion(() => unawaited(_probarYAbrir(d.accion)))
              : d,
        ),
  ];

  /// «!» si hay una misión secreta activa en la Aventura.
  int get _misionSecreta =>
      EventosServidor.instancia.misiones.isEmpty ? 0 : GloboAviso.alerta;

  /// La barra de abajo armada desde el diseño.
  Widget _barraAbajo() {
    final ninos = AppStyleData.of(context).isPlayful;
    final diseno = DisenoDatos.instancia.value;
    final estilo = diseno.barraEstilo;
    return BarraAbajo(
      estilo: estilo,
      botones: [
        for (final (id, d) in _destinos(diseno.barra))
          BotonBarra(
            id: id,
            titulo: d.titulo,
            color: d.color,
            globo: d.globo,
            destacado: id == 'jugar',
            // Solo el dibujo cuando trae el nombre adentro; si el servidor
            // todavía no mandó dibujo, queda el texto debajo.
            soloDibujo:
                estilo.conNombre && (estilo.imagenes[id] ?? d.imagen) != null,
            alTocar: d.accion,
            icono: Apagado(
              apagado: d.apagado,
              child: _dibujo(
                d,
                imagen: estilo.imagenes[id],
                tamano: id == 'jugar' ? estilo.altoJugar : estilo.alto,
                color: ninos
                    ? Colors.white
                    : (id == 'jugar'
                          ? AppColors.textPrimary
                          : AppColors.textSecondary),
              ),
            ),
          ),
      ],
    );
  }

  /// El ícono o la imagen de un destino.
  Widget _dibujo(
    _Destino d, {
    required double tamano,
    required Color color,
    String? imagen,
  }) {
    imagen ??= d.imagen;
    if (imagen != null) {
      return SizedBox.square(
        dimension: tamano,
        child: GameImage(imagen, semanticLabel: d.titulo),
      );
    }
    return Icon(d.icono, size: tamano, color: color);
  }
}
