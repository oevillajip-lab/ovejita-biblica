import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/ui/diseno.dart';
import '../../../core/ui/game_image.dart';
import '../../../core/ui/nav_buttons.dart';
import '../../../core/ui/scene_text.dart';
import '../bible_reader_screen.dart';
import '../bible_repository.dart';
import 'estilo_biblia.dart';
import 'estudio_biblia.dart';
import 'marca.dart';
import 'versiculo_vista.dart';
import 'grupo_estudio.dart';
import 'buscar_estudio.dart';
import '../buscador/buscador_biblia.dart';
import '../buscador/texto_resaltado.dart';
import '../../../core/ui/boton_leer.dart';
import '../../../core/guias/ayuda_al_entrar.dart';
import '../../../core/interfaz/pantalla_servidor.dart';
import '../../../core/interfaz/boton_servidor.dart';
import '../../../core/interfaz/interfaz.dart';

/// Qué se ve en «Mi estudio».
enum OrdenEstudio {
  todos,
  favoritos,
  marcados,
  notas;

  String get nombre => switch (this) {
    todos => Interfaz.t('estudio.estudio_screen.todos', 'Todos'),
    favoritos => Interfaz.t('estudio.estudio_screen.favoritos', 'Favoritos'),
    marcados => Interfaz.t('estudio.estudio_screen.marcados', 'Marcados'),
    notas => Interfaz.t('estudio.estudio_screen.notas', 'Notas'),
  };

  bool incluye(MarcaBiblia m) => switch (this) {
    OrdenEstudio.todos => true,
    OrdenEstudio.favoritos => m.favorito,
    OrdenEstudio.marcados => m.color != null,
    OrdenEstudio.notas => m.nota.trim().isNotEmpty,
  };
}

/// Mi estudio: todo lo marcado (colores, favoritos y notas), para repasar.
/// Al tocar una marca se abre la Biblia justo ahí.
class EstudioScreen extends StatefulWidget {
  const EstudioScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<EstudioScreen> createState() => _EstudioScreenState();
}

class _EstudioScreenState extends State<EstudioScreen> {
  late final Future<List<BibleBook>> _libros = widget.repository.books();
  OrdenEstudio _orden = OrdenEstudio.todos;

  /// Filtro por color; null = todos los colores.
  String? _filtro;

  /// Buscador: palabras del versículo, la nota o la cita («Juan 3:16»).
  final _buscar = TextEditingController();

  /// Texto de cada versículo marcado en la versión elegida (para buscar).
  Map<String, String> _textos = const {};

  /// De qué versión y qué marcas son los [_textos] cargados.
  String? _textosDe;

  Map<String, List<String>> _sinonimos = const {};

  /// Palabras encontradas, para marcarlas en las tarjetas.
  final Set<String> _resaltar = {};

  @override
  void initState() {
    super.initState();
    BuscadorBiblia.sinonimos().then((s) {
      if (mounted) setState(() => _sinonimos = s);
    });
  }

  /// Carga el texto de los versículos marcados (un capítulo a la vez, del
  /// teléfono). Las marcas de capítulo entero buscan en todo el capítulo.
  Future<void> _cargarTextos(List<MarcaBiblia> marcas) async {
    final repo = widget.repository;
    final clave =
        '${repo.translation.id}|${[for (final m in marcas) m.clave].join(',')}';
    if (_textosDe == clave) return;
    _textosDe = clave;
    final textos = await BuscarEstudio.textos(repo, marcas);
    if (mounted && _textosDe == clave) setState(() => _textos = textos);
  }

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  /// En orden bíblico, con la pestaña, el color y la búsqueda.
  List<MarcaBiblia> _ordenar(List<MarcaBiblia> todas, List<BibleBook> libros) {
    final pos = {for (final (i, b) in libros.indexed) b.id: i};
    final nombres = {for (final b in libros) b.id: b.name};
    final consulta = BuscarEstudio.consulta(_buscar.text);
    _resaltar.clear();
    if (consulta.isNotEmpty) unawaited(_cargarTextos(todas));
    final lista = [
      for (final m in todas)
        if (_orden.incluye(m) &&
            (_filtro == null || m.color == _filtro) &&
            (consulta.isEmpty ||
                BuscarEstudio.coincide(
                  consulta,
                  BuscarEstudio.palabrasDe(
                    libro: nombres[m.libro] ?? m.libro,
                    capitulo: m.capitulo,
                    versiculo: m.versiculo,
                    texto: _textos[m.clave] ?? '',
                    nota: m.nota,
                  ),
                  sinonimos: _sinonimos,
                  resaltar: _resaltar,
                )))
          m,
    ];
    lista.sort((a, b) {
      final l = (pos[a.libro] ?? 999).compareTo(pos[b.libro] ?? 999);
      if (l != 0) return l;
      final c = a.capitulo.compareTo(b.capitulo);
      return c != 0 ? c : a.versiculo.compareTo(b.versiculo);
    });
    return lista;
  }

  Future<void> _abrir(MarcaBiblia m, BibleBook libro) =>
      Navigator.of(context).push(
        RutaServidor<void>(
          builder: (_) => BibleReaderScreen(
            repository: widget.repository,
            book: libro,
            chapter: m.capitulo,
            versiculoInicial: m.esCapitulo ? null : m.versiculo,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final e = EstiloBiblia.de(context);
    return AyudaAlEntrar(
      clave: 'estudio',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'estudio.estudio_screen.mi_estudio',
                    'Mi estudio',
                  ),
                  showHome: false,
                ),
                Expanded(
                  child: FutureBuilder<List<BibleBook>>(
                    future: _libros,
                    builder: (context, snap) {
                      final libros = snap.data;
                      if (libros == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final porId = {for (final b in libros) b.id: b};
                      return ListenableBuilder(
                        listenable: EstudioBiblia.instancia,
                        builder: (context, _) {
                          final lista = _ordenar(
                            EstudioBiblia.instancia.marcas.toList(),
                            libros,
                          );
                          return ListView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                            children: [
                              _Orden(
                                orden: _orden,
                                e: e,
                                onCambiar: (o) => setState(() => _orden = o),
                              ),
                              const SizedBox(height: 10),
                              _Filtros(
                                filtro: _filtro,
                                e: e,
                                onCambiar: (f) => setState(
                                  () => _filtro = _filtro == f ? null : f,
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _buscar,
                                onChanged: (_) => setState(() {}),
                                decoration: InputDecoration(
                                  hintText: Interfaz.t(
                                    'estudio.estudio_screen.buscar_palabras_notas_o_juan',
                                    'Buscar palabras, notas o «Juan 3:16»',
                                  ),
                                  prefixIcon: const Icon(Icons.search),
                                  filled: true,
                                  fillColor: Colors.white,
                                  isDense: true,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              if (lista.isEmpty)
                                SceneText(
                                  EstudioBiblia.instancia.marcas.isEmpty
                                      ? Interfaz.t(
                                          'estudio.estudio_screen.toca_un_versiculo_mientras_lees_para',
                                          'Toca un versículo mientras lees para marcarlo con un color, guardarlo en favoritos o escribirle una nota. Todo aparece aquí para estudiar.',
                                        )
                                      : Interfaz.t(
                                          'estudio.estudio_screen.no_hay_marcas_con_este_filtro',
                                          'No hay marcas con este filtro.',
                                        ),
                                  fontSize: playful ? 18 : 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              // Agrupado por libro y capítulo, en orden.
                              for (final g in GrupoEstudio.armar(lista))
                                if (porId[g.libro] case final libro?)
                                  GrupoEstudio(
                                    titulo: '${libro.name} ${g.capitulo}',
                                    cantidad: g.marcas.length,
                                    abierto:
                                        _buscar.text.isNotEmpty ||
                                        lista.length <= 6,
                                    e: e,
                                    hijos: [
                                      for (final m in g.marcas)
                                        _Tarjeta(
                                          resaltar: _resaltar,
                                          marca: m,
                                          libro: libro,
                                          repository: widget.repository,
                                          e: e,
                                          onTap: () => _abrir(m, libro),
                                        ),
                                    ],
                                  ),
                            ],
                          );
                        },
                      );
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
}

/// Todos / Favoritos / Marcados / Notas.
class _Orden extends StatelessWidget {
  const _Orden({required this.orden, required this.e, required this.onCambiar});

  final OrdenEstudio orden;
  final EstiloBiblia e;
  final ValueChanged<OrdenEstudio> onCambiar;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: e.tarjeta(),
    child: TamanoComun(
      tamano: 15,
      child: Row(
        children: [
          for (final o in OrdenEstudio.values)
            Expanded(
              child: BotonServidor(
                id: 'estudio.estudio_screen.toque_toque',
                child: GestureDetector(
                  onTap: () => onCambiar(o),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: o == orden ? e.acento : Colors.white,
                      borderRadius: BorderRadius.circular(e.ninos ? 14 : 10),
                    ),
                    child: TextoUnaLinea(
                      o.nombre,
                      estilo: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        // Contraste: blanco sobre color, oscuro sobre blanco.
                        color: o == orden
                            ? Diseno.textoSobre(e.acento)
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Filtro por color (tocar de nuevo lo saca).
class _Filtros extends StatelessWidget {
  const _Filtros({
    required this.filtro,
    required this.e,
    required this.onCambiar,
  });

  final String? filtro;
  final EstiloBiblia e;
  final ValueChanged<String> onCambiar;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final c in ColorMarcador.todos)
        Semantics(
          button: true,
          selected: filtro == c.id,
          label: c.nombre,
          child: BotonServidor(
            id: 'estudio.estudio_screen.toque_toque_2',
            child: GestureDetector(
              onTap: () => onCambiar(c.id),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: c.punto,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: filtro == c.id ? e.texto : e.borde,
                    width: filtro == c.id ? 3.5 : e.anchoBorde,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Una marca: referencia, el versículo, su color, estrella y nota.
class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.marca,
    required this.libro,
    required this.repository,
    required this.e,
    required this.onTap,
    this.resaltar = const {},
  });

  final MarcaBiblia marca;
  final BibleBook libro;
  final BibleRepository repository;
  final EstiloBiblia e;
  final VoidCallback onTap;

  /// Palabras buscadas que se marcan en el texto (vacío: sin búsqueda).
  final Set<String> resaltar;

  String get _referencia => marca.esCapitulo
      ? Interfaz.f('estudio.estudio_screen.capitulo', '{1} {2} · capítulo', [
          libro.name,
          marca.capitulo,
        ])
      : '${libro.name} ${marca.capitulo}:${marca.versiculo}';

  /// Textos ya buscados (así no parpadean al redibujar).
  static final _textos = <String, Future<String?>>{};

  Future<String?> _texto() async {
    if (marca.esCapitulo) return null;
    final versos = await repository.chapter(libro.id, marca.capitulo);
    return versos.where((v) => v.number == marca.versiculo).firstOrNull?.text;
  }

  @override
  Widget build(BuildContext context) {
    final color = ColorMarcador.de(marca.color);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: BotonServidor(
        id: 'estudio.estudio_screen.toque_mi_nota_marca_nota',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            decoration: e.tarjeta(),
            clipBehavior: Clip.antiAlias,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 10, color: color?.punto ?? e.borde),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextoUnaLinea(
                                  _referencia,
                                  estilo: e.titulo,
                                ),
                              ),
                              if (marca.favorito)
                                const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: GameImage(imagenFavorito),
                                ),
                              // Escuchar el versículo y la nota.
                              FutureBuilder<String?>(
                                future: _textos.putIfAbsent(
                                  '${repository.translation.id}:${marca.clave}',
                                  _texto,
                                ),
                                builder: (context, snap) {
                                  final t = snap.data;
                                  if (t == null && marca.nota.isEmpty) {
                                    return const SizedBox.shrink();
                                  }
                                  return BotonLeer(
                                    tamano: 22,
                                    texto: [
                                      '$_referencia.',
                                      ?t,
                                      if (marca.nota.isNotEmpty)
                                        Interfaz.f(
                                          'estudio.estudio_screen.mi_nota',
                                          'Mi nota: {1}',
                                          [marca.nota],
                                        ),
                                    ].join(' '),
                                  );
                                },
                              ),
                            ],
                          ),
                          FutureBuilder<String?>(
                            future: _textos.putIfAbsent(
                              '${repository.translation.id}:${marca.clave}',
                              _texto,
                            ),
                            builder: (context, snap) {
                              final t = snap.data;
                              if (t == null) return const SizedBox.shrink();
                              return Container(
                                margin: const EdgeInsets.only(top: 6),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                color: color?.fondo,
                                child: TextoResaltado(
                                  texto: t,
                                  palabras: resaltar,
                                  resalte: e.acento.withValues(alpha: 0.3),
                                  estilo: TextStyle(
                                    fontSize: 15,
                                    height: 1.4,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              );
                            },
                          ),
                          if (marca.nota.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: GameImage(imagenNota),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    marca.nota,
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontStyle: FontStyle.italic,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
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
    );
  }
}
