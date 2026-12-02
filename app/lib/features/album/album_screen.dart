import 'dart:async';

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
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../adventure/adventure_map.dart';
import '../story/story_watch_screen.dart';
import 'album_datos.dart';
import 'descubiertos.dart';
import '../../core/sound/sonidos.dart';

/// Colores del álbum según el diseño activo: el normal (blanco y dorado,
/// como el armario) o el de niños (colores vivos con contorno). Siempre
/// letra oscura sobre fondo claro y clara sobre fondo oscuro.
class _Estilo {
  const _Estilo(this.ninos);

  final bool ninos;

  static const _coloresNinos = [
    PlayfulColors.blue,
    PlayfulColors.yellow,
    PlayfulColors.green,
    PlayfulColors.purple,
  ];

  /// Color propio de cada pestaña.
  Color acento(int pestana) =>
      ninos ? _coloresNinos[pestana % _coloresNinos.length] : AppColors.gold;

  /// Texto sobre el acento: en niños los colores son claros (letra
  /// oscura); el dorado lleva letra blanca, como el resto del juego.
  Color sobreAcento(int pestana) =>
      ninos ? PlayfulColors.outline : Colors.white;

  Color get hoja => ninos ? const Color(0xFFFFFBF0) : Colors.white;
  Color get borde => ninos ? PlayfulColors.outline : AppColors.goldSoft;
  double get anchoBorde => ninos ? 3 : 1.5;
  Color get texto => ninos ? PlayfulColors.outline : AppColors.textPrimary;
  Color get textoSuave =>
      ninos ? const Color(0xFF5E564E) : AppColors.textSecondary;
  Color get hueco => ninos ? const Color(0xFFEFE8D8) : const Color(0xFFF3F0EA);
  Color get bordeHueco =>
      ninos ? const Color(0xFFCFC4AE) : const Color(0xFFE3DED3);
  Color get candado =>
      ninos ? const Color(0xFFA89D88) : const Color(0xFFBDB8AD);
  Color figurita(int pestana) => ninos
      ? Color.lerp(acento(pestana), Colors.white, 0.78)!
      : AppColors.surface;
}

/// Álbum bíblico: pestañas arriba (personajes, historias, accesorios,
/// números) con su contador, y páginas que se pasan con Anterior /
/// Siguiente. Lo que se tiene es una figurita; lo que falta, un hueco con
/// candado (las historias muestran su nombre apagado). Tocar una figurita
/// abre su ficha, y desde ahí se pasa de una a otra con flechas. El armado
/// y los textos vienen de assets/album/.
class AlbumScreen extends StatefulWidget {
  const AlbumScreen({super.key});

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

typedef _Datos = (AdventureMap, AccessoryCatalog, AlbumDatos);

class _AlbumScreenState extends State<AlbumScreen> {
  late final Future<_Datos> _data =
      Future.wait([
        AdventureMap.load(),
        AccessoryCatalog.load(),
        AlbumDatos.load(),
        StoryCatalog.load(),
      ]).then(
        (r) => (
          r[0] as AdventureMap,
          r[1] as AccessoryCatalog,
          r[2] as AlbumDatos,
        ),
      );

  int _tab = 0;
  int _pagina = 0;
  PageController _paginas = PageController();

  @override
  void initState() {
    super.initState();
    // El álbum es colección: cuenta el mayor avance de todas las partidas.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(AppScope.of(context).loadAlbumStops());
    });
    _data.then(
      (_) {},
      onError: (Object error) async {
        // Sin los datos del álbum (por ejemplo, sin conexión la primera
        // vez) no se muestra un álbum vacío: aviso y se vuelve.
        debugPrint('Álbum: no se pudo abrir ($error)');
        if (mounted) await mostrarAvisoConexion(context);
        if (mounted) Navigator.of(context).maybePop();
      },
    );
  }

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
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
    final estilo = _Estilo(AppStyleData.of(context).isPlayful);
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
                    return _album(d, estilo);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _album(_Datos d, _Estilo estilo) {
    final (map, catalog, datos) = d;
    final app = AppScope.of(context);
    final found = personajesDescubiertos(map, app.albumStops);
    final stops = {for (final z in map.zones) z.id: z.stops.length};
    final owned = app.ownedAccessories;
    final historiasAbiertas = StoryCatalog.all
        .where((h) => StoryCatalog.isUnlocked(h, stops, app.albumStops))
        .length;
    final tab = _tab.clamp(0, datos.pestanas.length - 1);
    // Contador de cada pestaña ("5/59"); números no lleva.
    String? cuenta(String tipo) => switch (tipo) {
      'personajes' => '${found.length}/${personajes.length}',
      'historias' => '$historiasAbiertas/${StoryCatalog.all.length}',
      'accesorios' =>
        '${catalog.items.where((a) => (owned[a.id] ?? 0) > 0).length}'
            '/${catalog.items.length}',
      _ => null,
    };
    final hechas = _paginasDe(datos.pestanas[tab], tab, d, found, estilo);
    // Nunca una página en blanco: si no hay nada que mostrar, se dice.
    final paginas = hechas.isNotEmpty
        ? hechas
        : [
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'Todavía no hay nada aquí. ¡Sigue jugando para llenar '
                  'esta parte del álbum!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: estilo.textoSuave,
                  ),
                ),
              ),
            ),
          ];
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(
            children: [
              for (final (i, p) in datos.pestanas.indexed)
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: i == 0 ? 0 : 4,
                      right: i == datos.pestanas.length - 1 ? 0 : 4,
                    ),
                    child: _BotonPestana(
                      nombre: p.nombre,
                      cuenta: cuenta(p.tipo),
                      elegida: i == tab,
                      estilo: estilo,
                      indice: i,
                      onTap: () => _elegirPestana(i),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: estilo.hoja,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: estilo.borde, width: estilo.anchoBorde),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              // El pie va dentro de la hoja clara: se lee igual con el
              // cielo de día o de noche detrás.
              child: Column(
                children: [
                  Expanded(
                    child: PageView(
                      controller: _paginas,
                      onPageChanged: (p) {
                        unawaited(Sonidos.instance.tocar('pagina'));
                        setState(() => _pagina = p);
                      },
                      children: paginas,
                    ),
                  ),
                  _Pie(
                    pagina: _pagina,
                    total: paginas.length,
                    color: estilo.ninos ? estilo.texto : estilo.acento(tab),
                    textoSuave: estilo.textoSuave,
                    onIr: _irA,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  List<Widget> _paginasDe(
    PestanaAlbum p,
    int tab,
    _Datos d,
    Set<String> found,
    _Estilo estilo,
  ) {
    final (map, catalog, datos) = d;
    final app = AppScope.of(context);
    List<List<T>> trozos<T>(List<T> l) => [
      for (var i = 0; i < l.length; i += datos.porPagina)
        l.sublist(i, math.min(i + datos.porPagina, l.length)),
    ];
    final filas = (datos.porPagina / datos.columnas).ceil();
    switch (p.tipo) {
      case 'personajes':
        final porId = {for (final x in personajes) x.id: x};
        // En el orden de la aventura: zona por zona.
        final orden = [for (final z in map.zones) ...?personajesPorZona[z.id]];
        final fichas = [
          for (final id in orden)
            if (found.contains(id) && porId[id] != null)
              _Ficha(
                porId[id]!.imagen,
                porId[id]!.nombre,
                datos.personajes[id]?.texto ?? '',
                datos.personajes[id]?.cita,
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
                  columnas: datos.columnas,
                  filas: filas,
                  estilo: estilo,
                  tab: tab,
                  figuritas: [
                    for (final id in ids)
                      if (porId[id] case final x?)
                        _Figurita(
                          imagen: x.imagen,
                          nombre: x.nombre,
                          tiene: found.contains(id),
                          onTap: () => _verFichas(
                            fichas,
                            indice[x.imagen] ?? 0,
                            estilo,
                            tab,
                          ),
                        ),
                  ],
                ),
        ];
      case 'historias':
        final stops = {for (final z in map.zones) z.id: z.stops.length};
        bool abierta(Historia h) =>
            StoryCatalog.isUnlocked(h, stops, app.albumStops);
        return [
          for (final z in map.zones)
            if (StoryCatalog.ofZone(z.id).isNotEmpty)
              for (final hs in trozos(StoryCatalog.ofZone(z.id)))
                _PaginaHistorias(
                  titulo: z.name,
                  historias: hs,
                  tiene: StoryCatalog.ofZone(z.id).where(abierta).length,
                  total: StoryCatalog.ofZone(z.id).length,
                  abierta: abierta,
                  estilo: estilo,
                  tab: tab,
                ),
        ];
      case 'accesorios':
        final owned = app.ownedAccessories;
        bool tiene(String id) => (owned[id] ?? 0) > 0;
        // En el orden en que se consiguen: primero los libres y después
        // los de cada zona (dentro de cada una, como vienen).
        final ordenados = [for (final (i, a) in catalog.items.indexed) (i, a)]
          ..sort((x, y) {
            final z = x.$2.zone.compareTo(y.$2.zone);
            return z != 0 ? z : x.$1.compareTo(y.$1);
          });
        final items = [for (final (_, a) in ordenados) a];
        final fichas = [
          for (final s in catalog.slots)
            for (final a in items)
              if (a.slot == s.id && tiene(a.id))
                _Ficha(a.image, a.name, datos.accesorios[a.id] ?? '', null),
        ];
        final indice = {for (final (i, f) in fichas.indexed) f.imagen: i};
        return [
          for (final s in catalog.slots)
            if (items.any((a) => a.slot == s.id))
              for (final grupo in trozos([
                for (final a in items)
                  if (a.slot == s.id) a,
              ]))
                _PaginaFiguritas(
                  titulo: s.name,
                  tiene: items
                      .where((a) => a.slot == s.id && tiene(a.id))
                      .length,
                  total: items.where((a) => a.slot == s.id).length,
                  columnas: datos.columnas,
                  filas: filas,
                  estilo: estilo,
                  tab: tab,
                  figuritas: [
                    for (final a in grupo)
                      _Figurita(
                        imagen: a.image,
                        nombre: a.name,
                        tiene: tiene(a.id),
                        cantidad: owned[a.id] ?? 0,
                        onTap: () => _verFichas(
                          fichas,
                          indice[a.image] ?? 0,
                          estilo,
                          tab,
                        ),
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
            estilo: estilo,
          ),
        ];
    }
  }

  void _verFichas(List<_Ficha> fichas, int inicial, _Estilo estilo, int tab) {
    if (fichas.isEmpty) return;
    showDialog<void>(
      context: context,
      builder: (_) => _VisorFichas(
        fichas: fichas,
        inicial: inicial,
        estilo: estilo,
        tab: tab,
      ),
    );
  }
}

/// Botón de pestaña con su contador, como los botones del juego.
class _BotonPestana extends StatelessWidget {
  const _BotonPestana({
    required this.nombre,
    required this.cuenta,
    required this.elegida,
    required this.estilo,
    required this.indice,
    required this.onTap,
  });

  final String nombre;
  final String? cuenta;
  final bool elegida;
  final _Estilo estilo;
  final int indice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fondo = elegida ? estilo.acento(indice) : estilo.hoja;
    final letra = elegida ? estilo.sobreAcento(indice) : estilo.texto;
    return Material(
      color: fondo,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: estilo.ninos
              ? PlayfulColors.outline
              : (elegida ? AppColors.gold : AppColors.goldSoft),
          width: estilo.ninos ? 2.5 : 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: SizedBox(
          height: 58,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    nombre,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: letra,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                // Segundo renglón siempre: el contador, o un ícono si la
                // pestaña no cuenta nada (así todas quedan parejas).
                SizedBox(
                  height: 18,
                  child: cuenta != null
                      ? Text(
                          cuenta!,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: letra,
                          ),
                        )
                      : Icon(Icons.bar_chart_rounded, size: 18, color: letra),
                ),
              ],
            ),
          ),
        ),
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
    required this.textoSuave,
    required this.onIr,
  });

  final int pagina;
  final int total;
  final Color color;
  final Color textoSuave;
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
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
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
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: FondoEscena.oscuroEn(context)
                    ? TextoFondo.suave(context)
                    : textoSuave,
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
  const _Encabezado({
    required this.titulo,
    required this.cuenta,
    required this.estilo,
    required this.tab,
  });

  final String titulo;
  final String cuenta;
  final _Estilo estilo;
  final int tab;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              titulo,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: estilo.texto,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: estilo.acento(tab),
              borderRadius: BorderRadius.circular(14),
              border: estilo.ninos
                  ? Border.all(color: PlayfulColors.outline, width: 2)
                  : null,
            ),
            child: Text(
              cuenta,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                color: estilo.sobreAcento(tab),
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
    required this.columnas,
    required this.filas,
    required this.estilo,
    required this.tab,
    required this.figuritas,
  });

  final String titulo;
  final int tiene;
  final int total;
  final int columnas;

  /// Filas de una página llena: las figuritas tienen siempre el mismo
  /// tamaño y ocupan la página (aunque la zona tenga pocas).
  final int filas;
  final _Estilo estilo;
  final int tab;
  final List<_Figurita> figuritas;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Encabezado(
          titulo: titulo,
          cuenta: '$tiene/$total',
          estilo: estilo,
          tab: tab,
        ),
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
                    _FiguritaVista(figurita: f, estilo: estilo, tab: tab),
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

/// Figurita con su nombre, o hueco apagado solo con candado.
class _FiguritaVista extends StatelessWidget {
  const _FiguritaVista({
    required this.figurita,
    required this.estilo,
    required this.tab,
  });

  final _Figurita figurita;
  final _Estilo estilo;
  final int tab;

  @override
  Widget build(BuildContext context) {
    final f = figurita;
    final forma = BorderRadius.circular(18);
    if (!f.tiene) {
      return Container(
        decoration: BoxDecoration(
          color: estilo.hueco,
          borderRadius: forma,
          border: Border.all(color: estilo.bordeHueco, width: 2),
        ),
        child: Center(
          child: Icon(Icons.lock_rounded, size: 34, color: estilo.candado),
        ),
      );
    }
    return Material(
      color: estilo.figurita(tab),
      shape: RoundedRectangleBorder(
        borderRadius: forma,
        side: BorderSide(
          color: estilo.ninos ? PlayfulColors.outline : AppColors.goldSoft,
          width: estilo.ninos ? 2.5 : 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: forma,
        onTap: f.onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
              child: Column(
                children: [
                  Expanded(child: GameImage(f.imagen)),
                  const SizedBox(height: 4),
                  Text(
                    f.nombre,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.1,
                      fontWeight: FontWeight.w900,
                      color: estilo.texto,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: estilo.acento(tab),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'x${f.cantidad}',
                    style: TextStyle(
                      color: estilo.sobreAcento(tab),
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaginaHistorias extends StatelessWidget {
  const _PaginaHistorias({
    required this.titulo,
    required this.historias,
    required this.tiene,
    required this.total,
    required this.abierta,
    required this.estilo,
    required this.tab,
  });

  final String titulo;
  final List<Historia> historias;
  final int tiene;
  final int total;
  final bool Function(Historia) abierta;
  final _Estilo estilo;
  final int tab;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _Encabezado(
          titulo: titulo,
          cuenta: '$tiene/$total',
          estilo: estilo,
          tab: tab,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              for (final h in historias)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _FilaHistoria(
                    historia: h,
                    abierta: abierta(h),
                    estilo: estilo,
                    tab: tab,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Historia abierta (se puede ver) o cerrada: su nombre apagado con
/// candado, como algo que todavía no se descubrió.
class _FilaHistoria extends StatelessWidget {
  const _FilaHistoria({
    required this.historia,
    required this.abierta,
    required this.estilo,
    required this.tab,
  });

  final Historia historia;
  final bool abierta;
  final _Estilo estilo;
  final int tab;

  @override
  Widget build(BuildContext context) {
    final forma = BorderRadius.circular(16);
    return Material(
      color: abierta ? estilo.figurita(tab) : estilo.hueco,
      shape: RoundedRectangleBorder(
        borderRadius: forma,
        side: BorderSide(
          color: abierta
              ? (estilo.ninos ? PlayfulColors.outline : AppColors.goldSoft)
              : estilo.bordeHueco,
          width: abierta && estilo.ninos ? 2.5 : 1.5,
        ),
      ),
      child: InkWell(
        borderRadius: forma,
        onTap: abierta
            ? () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      StoryWatchScreen(historia: historia, reward: false),
                ),
              )
            : () => showGameToast(
                context,
                'Sigue avanzando en el mapa para descubrir esta historia.',
              ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(
                abierta ? Icons.auto_stories_rounded : Icons.lock_rounded,
                color: abierta
                    ? (estilo.ninos ? estilo.texto : AppColors.gold)
                    : estilo.candado,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  historia.titulo,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: abierta ? estilo.texto : estilo.candado,
                  ),
                ),
              ),
              if (abierta)
                Icon(
                  Icons.play_circle_fill_rounded,
                  size: 28,
                  color: estilo.ninos ? estilo.texto : AppColors.gold,
                ),
            ],
          ),
        ),
      ),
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
                Icon(icon, color: estilo.ninos ? estilo.texto : AppColors.gold),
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
                    '${_i + 1} de $n',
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
