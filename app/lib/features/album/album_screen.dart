import 'dart:async';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/accessories/accessory_catalog.dart';
import '../../core/app_scope.dart';
import '../../core/content/historias.dart';
import '../../core/content/personajes.dart';
import '../../core/ui/economy_icons.dart';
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
import '../../core/app_state.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/ui/icono_juego.dart';

part 'widgets/figuritas.dart';
part 'widgets/historias.dart';
part 'widgets/numeros.dart';
part 'widgets/pestanas.dart';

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
    return AyudaAlEntrar(
      clave: 'album',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t('album.album_screen.mi_album', 'Mi álbum'),
                ),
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
                  Interfaz.t(
                    'album.album_screen.todavia_no_hay_nada_aqui_sigue',
                    'Todavía no hay nada aquí. ¡Sigue jugando para llenar esta parte del álbum!',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: TextoFondo.suave(context),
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
        // Agrupados igual que las pestañas del Armario (Accesorios junta
        // alas, mano y al lado): lo que el servidor diga allá vale acá.
        final porPestana = [
          for (final p in catalog.pestanas)
            (
              p,
              [
                for (final a in items)
                  if (p.secciones.contains(a.slot)) a,
              ],
            ),
        ];
        final fichas = [
          for (final (_, suyos) in porPestana)
            for (final a in suyos)
              if (tiene(a.id))
                _Ficha(
                  a.icono,
                  a.name,
                  a.texto.isNotEmpty ? a.texto : datos.accesorios[a.id] ?? '',
                  null,
                ),
        ];
        final indice = {for (final (i, f) in fichas.indexed) f.imagen: i};
        return [
          for (final (p, suyos) in porPestana)
            if (suyos.isNotEmpty)
              for (final grupo in trozos(suyos))
                _PaginaFiguritas(
                  titulo: p.name,
                  tiene: suyos.where((a) => tiene(a.id)).length,
                  total: suyos.length,
                  columnas: datos.columnas,
                  filas: filas,
                  estilo: estilo,
                  tab: tab,
                  figuritas: [
                    for (final a in grupo)
                      _Figurita(
                        imagen: a.icono,
                        nombre: a.name,
                        tiene: tiene(a.id),
                        cantidad: owned[a.id] ?? 0,
                        onTap: () => _verFichas(
                          fichas,
                          indice[a.icono] ?? 0,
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
