import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/app_scope.dart';
import '../../core/content/historias.dart';
import '../../core/content/personajes.dart';
import '../../core/content/story_catalog.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../adventure/adventure_map.dart';
import '../story/story_watch_screen.dart';
import 'album_datos.dart';
import 'descubiertos.dart';

/// Álbum bíblico como un libro: se abre desde la tapa, tiene pestañas
/// (personajes, historias, accesorios, números) y páginas que se pasan con
/// Anterior / Siguiente. Lo que se tiene es una figurita; lo que falta, un
/// hueco con candado. Tocar una figurita abre su ficha, y desde ahí se pasa
/// de una a otra con flechas. El diseño viene de assets/album/album.json.
class AlbumScreen extends StatefulWidget {
  const AlbumScreen({super.key});

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

typedef _Datos = (AdventureMap, AccessoryCatalog, AlbumDatos);

class _AlbumScreenState extends State<AlbumScreen>
    with SingleTickerProviderStateMixin {
  late final Future<_Datos> _data =
      Future.wait([
        AdventureMap.load(),
        AccessoryCatalog.load(),
        AlbumDatos.load(),
      ]).then(
        (r) => (
          r[0] as AdventureMap,
          r[1] as AccessoryCatalog,
          r[2] as AlbumDatos,
        ),
      );

  late final AnimationController _tapa = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  bool _abierto = false;
  int _tab = 0;
  int _pagina = 0;
  PageController _paginas = PageController();

  @override
  void initState() {
    super.initState();
    _data.then(
      (_) {},
      onError: (Object error) async {
        // Sin los datos del álbum (por ejemplo, sin conexión la primera
        // vez) no se muestra un libro vacío: aviso y se vuelve.
        debugPrint('Álbum: no se pudo abrir ($error)');
        if (mounted) await mostrarAvisoConexion(context);
        if (mounted) Navigator.of(context).maybePop();
      },
    );
  }

  @override
  void dispose() {
    _tapa.dispose();
    _paginas.dispose();
    super.dispose();
  }

  Future<void> _abrir() async {
    await _tapa.forward();
    if (mounted) setState(() => _abierto = true);
  }

  void _elegirPestana(int i) {
    if (i == _tab) return;
    final viejo = _paginas;
    setState(() {
      _tab = i;
      _pagina = 0;
      _paginas = PageController();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => viejo.dispose());
  }

  void _irA(int pagina) => _paginas.animateToPage(
    pagina,
    duration: const Duration(milliseconds: 350),
    curve: Curves.easeOutCubic,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Mi álbum'),
              Expanded(
                child: FutureBuilder<_Datos>(
                  future: _data,
                  builder: (context, snap) {
                    final d = snap.data;
                    if (d == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final app = AppScope.of(context);
                    final found = personajesDescubiertos(d.$1, app.stopsDone);
                    return _abierto
                        ? _libro(d, found)
                        : _Tapa(
                            datos: d.$3,
                            giro: _tapa,
                            tiene: found.length,
                            total: personajes.length,
                            onAbrir: _abrir,
                          );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _libro(_Datos d, Set<String> found) {
    final datos = d.$3;
    final tab = _tab.clamp(0, datos.pestanas.length - 1);
    final pestana = datos.pestanas[tab];
    final hechas = _paginasDe(pestana, d, found);
    // Nunca una página en blanco: si no hay nada que mostrar, se dice.
    final paginas = hechas.isNotEmpty
        ? hechas
        : [
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Todavía no hay nada aquí. ¡Sigue jugando para llenar '
                  'esta parte del álbum!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF6B5A44),
                  ),
                ),
              ),
            ),
          ];
    return Column(
      children: [
        _Pestanas(
          pestanas: datos.pestanas,
          elegida: tab,
          onElegir: _elegirPestana,
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.fromLTRB(10, 0, 10, 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: pestana.color, width: 4),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GameImage(datos.pagina, fit: BoxFit.fill),
                  ),
                  PageView(
                    controller: _paginas,
                    onPageChanged: (p) => setState(() => _pagina = p),
                    children: paginas,
                  ),
                ],
              ),
            ),
          ),
        ),
        _Pie(
          pagina: _pagina,
          total: paginas.length,
          color: pestana.color,
          onIr: _irA,
        ),
      ],
    );
  }

  List<Widget> _paginasDe(PestanaAlbum p, _Datos d, Set<String> found) {
    final (map, catalog, datos) = d;
    final app = AppScope.of(context);
    List<List<T>> trozos<T>(List<T> l) => [
      for (var i = 0; i < l.length; i += datos.porPagina)
        l.sublist(i, math.min(i + datos.porPagina, l.length)),
    ];
    switch (p.tipo) {
      case 'personajes':
        final porId = {for (final x in personajes) x.id: x};
        // Las fichas que se pueden recorrer: solo las desbloqueadas.
        final fichas = [
          for (final x in personajes)
            if (found.contains(x.id))
              _Ficha(
                x.imagen,
                x.nombre,
                datos.personajes[x.id]?.texto ?? '',
                datos.personajes[x.id]?.cita,
              ),
        ];
        final indice = {for (final (i, f) in fichas.indexed) f.imagen: i};
        return [
          for (final z in map.zones)
            if ((personajesPorZona[z.id] ?? const []).isNotEmpty)
              for (final ids in trozos(personajesPorZona[z.id]!))
                _PaginaFiguritas(
                  titulo: z.name,
                  tiene: personajesPorZona[z.id]!.where(found.contains).length,
                  total: personajesPorZona[z.id]!.length,
                  marco: datos.marco,
                  columnas: datos.columnas,
                  filas: (datos.porPagina / datos.columnas).ceil(),
                  figuritas: [
                    for (final id in ids)
                      if (porId[id] case final x?)
                        _Figurita(
                          imagen: x.imagen,
                          nombre: x.nombre,
                          tiene: found.contains(id),
                          onTap: () =>
                              _verFichas(fichas, indice[x.imagen] ?? 0),
                        ),
                  ],
                ),
        ];
      case 'historias':
        final stops = {for (final z in map.zones) z.id: z.stops.length};
        return [
          for (final z in map.zones)
            if (StoryCatalog.ofZone(z.id).isNotEmpty)
              for (final hs in trozos(StoryCatalog.ofZone(z.id)))
                _PaginaHistorias(
                  titulo: z.name,
                  historias: hs,
                  tiene: StoryCatalog.ofZone(z.id)
                      .where(
                        (h) => StoryCatalog.isUnlocked(h, stops, app.stopsDone),
                      )
                      .length,
                  abierta: (h) =>
                      StoryCatalog.isUnlocked(h, stops, app.stopsDone),
                ),
        ];
      case 'accesorios':
        final owned = app.ownedAccessories;
        bool tiene(String id) => (owned[id] ?? 0) > 0;
        final fichas = [
          for (final a in catalog.items)
            if (tiene(a.id))
              _Ficha(a.image, a.name, datos.accesorios[a.id] ?? '', null),
        ];
        final indice = {for (final (i, f) in fichas.indexed) f.imagen: i};
        return [
          for (final s in catalog.slots)
            if (catalog.items.any((a) => a.slot == s.id))
              for (final items in trozos([
                for (final a in catalog.items)
                  if (a.slot == s.id) a,
              ]))
                _PaginaFiguritas(
                  titulo: s.name,
                  tiene: catalog.items
                      .where((a) => a.slot == s.id && tiene(a.id))
                      .length,
                  total: catalog.items.where((a) => a.slot == s.id).length,
                  marco: datos.marco,
                  columnas: datos.columnas,
                  filas: (datos.porPagina / datos.columnas).ceil(),
                  figuritas: [
                    for (final a in items)
                      _Figurita(
                        imagen: a.image,
                        nombre: a.name,
                        tiene: tiene(a.id),
                        cantidad: owned[a.id] ?? 0,
                        onTap: () => _verFichas(fichas, indice[a.image] ?? 0),
                      ),
                  ],
                ),
        ];
      default:
        return [
          _PaginaNumeros(
            personajes: found.length,
            totalPersonajes: personajes.length,
            accesorios: app.ownedAccessories.values.where((n) => n > 0).length,
            totalAccesorios: catalog.items.length,
            totalParadas: map.zones.fold(0, (s, z) => s + z.stops.length),
          ),
        ];
    }
  }

  void _verFichas(List<_Ficha> fichas, int inicial) {
    if (fichas.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (_) => _VisorFichas(fichas: fichas, inicial: inicial),
    );
  }
}

/// Tapa del libro: al tocarla gira como una tapa que se abre.
class _Tapa extends StatelessWidget {
  const _Tapa({
    required this.datos,
    required this.giro,
    required this.tiene,
    required this.total,
    required this.onAbrir,
  });

  final AlbumDatos datos;
  final Animation<double> giro;
  final int tiene;
  final int total;
  final VoidCallback onAbrir;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: AspectRatio(
          aspectRatio: 0.75,
          child: AnimatedBuilder(
            animation: giro,
            builder: (context, child) => Transform(
              alignment: Alignment.centerLeft,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0012)
                ..rotateY(-math.pi / 2 * Curves.easeIn.transform(giro.value)),
              child: child,
            ),
            child: GestureDetector(
              onTap: onAbrir,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x55000000),
                      blurRadius: 18,
                      offset: Offset(6, 8),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      GameImage(datos.tapa, fit: BoxFit.cover),
                      Align(
                        alignment: const Alignment(0, -0.62),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 30),
                          child: Text(
                            datos.titulo,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFF6D98B),
                              shadows: [
                                Shadow(
                                  color: Color(0x99000000),
                                  blurRadius: 4,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Align(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$tiene',
                              style: const TextStyle(
                                fontSize: 46,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFFF6D98B),
                              ),
                            ),
                            Text(
                              'de $total personajes',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFFF6D98B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Align(
                        alignment: const Alignment(0, 0.78),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 22,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF6D98B),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.menu_book_rounded,
                                color: Color(0xFF6B3E1E),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Toca para abrir',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF6B3E1E),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pestañas del libro, como señaladores de colores.
class _Pestanas extends StatelessWidget {
  const _Pestanas({
    required this.pestanas,
    required this.elegida,
    required this.onElegir,
  });

  final List<PestanaAlbum> pestanas;
  final int elegida;
  final ValueChanged<int> onElegir;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, p) in pestanas.indexed)
            Expanded(
              child: GestureDetector(
                onTap: () => onElegir(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: i == elegida ? 48 : 38,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == elegida
                        ? p.color
                        : Color.lerp(p.color, Colors.white, 0.55),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(14),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        p.nombre,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: i == elegida
                              ? Colors.white
                              : const Color(0xFF5B5248),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Anterior · Página n de N · Siguiente.
class _Pie extends StatelessWidget {
  const _Pie({
    required this.pagina,
    required this.total,
    required this.color,
    required this.onIr,
  });

  final int pagina;
  final int total;
  final Color color;
  final ValueChanged<int> onIr;

  @override
  Widget build(BuildContext context) {
    Widget boton(
      IconData icon,
      String texto,
      int? destino, {
      bool alFinal = false,
    }) {
      final activo = destino != null;
      final tono = activo ? color : const Color(0xFFCFC9BD);
      final partes = [
        Icon(icon, color: tono),
        Text(
          texto,
          style: TextStyle(
            fontWeight: FontWeight.w900,
            fontSize: 15,
            color: tono,
          ),
        ),
      ];
      return TextButton(
        onPressed: activo ? () => onIr(destino) : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: alFinal ? partes.reversed.toList() : partes,
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      child: Row(
        children: [
          boton(
            Icons.chevron_left_rounded,
            'Anterior',
            pagina > 0 ? pagina - 1 : null,
          ),
          Expanded(
            child: Text(
              total <= 1 ? '' : 'Página ${pagina + 1} de $total',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          boton(
            Icons.chevron_right_rounded,
            'Siguiente',
            pagina < total - 1 ? pagina + 1 : null,
            alFinal: true,
          ),
        ],
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  const _Encabezado({required this.titulo, required this.cuenta});

  final String titulo;
  final String cuenta;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              titulo,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Color(0xFF4A3A28),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0x1A6B3E1E),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              cuenta,
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: Color(0xFF6B3E1E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaginaFiguritas extends StatelessWidget {
  const _PaginaFiguritas({
    required this.titulo,
    required this.tiene,
    required this.total,
    required this.marco,
    required this.columnas,
    required this.filas,
    required this.figuritas,
  });

  final String titulo;
  final int tiene;
  final int total;
  final String marco;
  final int columnas;

  /// Filas de una página llena: las figuritas tienen siempre el mismo
  /// tamaño y ocupan la página (aunque la zona tenga pocas).
  final int filas;
  final List<_Figurita> figuritas;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Encabezado(titulo: titulo, cuenta: '$tiene/$total'),
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              const espacio = 12.0;
              final ancho =
                  (box.maxWidth - 32 - espacio * (columnas - 1)) / columnas;
              final alto = (box.maxHeight - 16 - espacio * (filas - 1)) / filas;
              return GridView.count(
                crossAxisCount: columnas,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                mainAxisSpacing: espacio,
                crossAxisSpacing: espacio,
                childAspectRatio: alto <= 0 ? 0.78 : ancho / alto,
                children: [
                  for (final f in figuritas)
                    _FiguritaVista(figurita: f, marco: marco),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _Figurita {
  const _Figurita({
    required this.imagen,
    required this.nombre,
    required this.tiene,
    required this.onTap,
    this.cantidad = 0,
  });

  final String imagen;
  final String nombre;
  final bool tiene;
  final VoidCallback onTap;
  final int cantidad;
}

/// Figurita pegada (con su nombre) o hueco apagado con candado.
class _FiguritaVista extends StatelessWidget {
  const _FiguritaVista({required this.figurita, required this.marco});

  final _Figurita figurita;
  final String marco;

  @override
  Widget build(BuildContext context) {
    final f = figurita;
    if (!f.tiene) {
      return Container(
        decoration: BoxDecoration(
          color: const Color(0x14000000),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x22000000), width: 2),
        ),
        child: const Center(
          child: Icon(Icons.lock_rounded, size: 30, color: Color(0x40000000)),
        ),
      );
    }
    return GestureDetector(
      onTap: f.onTap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          GameImage(marco, fit: BoxFit.fill),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: Column(
              children: [
                Expanded(child: GameImage(f.imagen)),
                const SizedBox(height: 2),
                Text(
                  f.nombre,
                  maxLines: 2,
                  textAlign: TextAlign.center,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (f.cantidad > 1)
            Align(
              alignment: Alignment.topRight,
              child: Container(
                margin: const EdgeInsets.all(6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: PlayfulColors.orange,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'x${f.cantidad}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PaginaHistorias extends StatelessWidget {
  const _PaginaHistorias({
    required this.titulo,
    required this.historias,
    required this.tiene,
    required this.abierta,
  });

  final String titulo;
  final List<Historia> historias;
  final int tiene;
  final bool Function(Historia) abierta;

  @override
  Widget build(BuildContext context) {
    final total = StoryCatalog.ofZone(historias.first.zona).length;
    return Column(
      children: [
        _Encabezado(titulo: titulo, cuenta: '$tiene/$total'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              for (final h in historias)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: abierta(h)
                      ? Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: const BorderSide(
                                color: Color(0xFFE8C77A),
                                width: 2,
                              ),
                            ),
                            leading: const Icon(
                              Icons.auto_stories_rounded,
                              color: AppColors.gold,
                            ),
                            title: Text(
                              h.titulo,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            trailing: const Icon(
                              Icons.play_circle_fill_rounded,
                              color: AppColors.gold,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => StoryWatchScreen(
                                  historia: h,
                                  reward: false,
                                ),
                              ),
                            ),
                          ),
                        )
                      : Container(
                          height: 56,
                          decoration: BoxDecoration(
                            color: const Color(0x14000000),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: const Color(0x22000000),
                              width: 2,
                            ),
                          ),
                          child: const Center(
                            child: Icon(
                              Icons.lock_rounded,
                              color: Color(0x40000000),
                            ),
                          ),
                        ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PaginaNumeros extends StatelessWidget {
  const _PaginaNumeros({
    required this.personajes,
    required this.totalPersonajes,
    required this.accesorios,
    required this.totalAccesorios,
    required this.totalParadas,
  });

  final int personajes;
  final int totalPersonajes;
  final int accesorios;
  final int totalAccesorios;
  final int totalParadas;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final names = app.config.economy;
    final rows = <(IconData, String, String)>[
      (Icons.trending_up_rounded, 'Nivel', '${app.level.level}'),
      (Icons.directions_walk_rounded, 'Pasos', '${app.steps}'),
      (Icons.grass_rounded, names.food, '${app.espigas}'),
      (Icons.star_rounded, names.coins, '${app.talentos}'),
      (Icons.light_rounded, 'Lámparas', '${app.lamps}'),
      (
        Icons.flag_rounded,
        'Paradas del mapa',
        '${app.stopsDone} de $totalParadas',
      ),
      (
        Icons.people_alt_rounded,
        'Personajes',
        '$personajes de $totalPersonajes',
      ),
      (
        Icons.checkroom_rounded,
        'Accesorios',
        '$accesorios de $totalAccesorios',
      ),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final (icon, label, value) in rows)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xCCFFFFFF),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFEBDDB8), width: 1.5),
            ),
            child: Row(
              children: [
                Icon(icon, color: const Color(0xFFB4541E)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 17,
                    color: AppColors.textPrimary,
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

/// Ficha abierta: dibujo grande, nombre y su historia. Con las flechas (o
/// deslizando) se pasa a la anterior o a la siguiente sin cerrar.
class _VisorFichas extends StatefulWidget {
  const _VisorFichas({required this.fichas, required this.inicial});

  final List<_Ficha> fichas;
  final int inicial;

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
    final n = widget.fichas.length;
    Widget flecha(IconData icon, int? destino) => IconButton.filled(
      onPressed: destino == null ? null : () => _ir(destino),
      icon: Icon(icon, size: 30),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.gold,
        disabledBackgroundColor: const Color(0xFFE8E3D8),
        foregroundColor: Colors.white,
        disabledForegroundColor: const Color(0xFFBDB8AD),
      ),
    );
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 40),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 620),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF0),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: const Color(0xFFE8C77A), width: 4),
        ),
        child: Column(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _c,
                onPageChanged: (i) => setState(() => _i = i),
                children: [
                  for (final f in widget.fichas)
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
                      child: Column(
                        children: [
                          SizedBox(height: 210, child: GameImage(f.imagen)),
                          const SizedBox(height: 10),
                          Text(
                            f.nombre,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (f.cita != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              f.cita!,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.gold,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Text(
                            f.texto,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16.5,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                children: [
                  flecha(Icons.chevron_left_rounded, _i > 0 ? _i - 1 : null),
                  Expanded(
                    child: Text(
                      '${_i + 1} de $n',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  flecha(
                    Icons.chevron_right_rounded,
                    _i < n - 1 ? _i + 1 : null,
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
