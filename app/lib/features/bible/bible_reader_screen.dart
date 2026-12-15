import '../../core/guias/boton_ayuda.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/economy_icons.dart';
import '../../core/ui/game_dialog.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/game_image.dart';
import 'bible_repository.dart';
import 'estudio/estilo_biblia.dart';
import 'estudio/estudio_biblia.dart';
import 'estudio/marca.dart';
import 'estudio/menu_marca.dart';
import 'estudio/versiculo_vista.dart';
import 'elegir_version.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/ui/boton_leer.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Lectura de un capítulo. Fondo claro y letra oscura, con tamaño ajustable.
/// Cada versículo va en su renglón con el número destacado; al tocarlo se
/// marca con un color, se guarda en favoritos o se le escribe una nota.
class BibleReaderScreen extends StatefulWidget {
  const BibleReaderScreen({
    super.key,
    required this.repository,
    required this.book,
    required this.chapter,
    this.versiculoInicial,
  });

  final BibleRepository repository;
  final BibleBook book;
  final int chapter;

  /// Abrir justo en este versículo (desde «Mi estudio»).
  final int? versiculoInicial;

  @override
  State<BibleReaderScreen> createState() => _BibleReaderScreenState();
}

class _BibleReaderScreenState extends State<BibleReaderScreen> {
  /// Versión que se está leyendo (se puede cambiar desde arriba).
  late BibleRepository _repo = widget.repository;
  late BibleBook _book = widget.book;
  late int _chapter = widget.chapter;
  late Future<List<BibleVerse>> _verses;
  final _scroll = ScrollController();

  /// Para ir a un versículo (cada uno tiene su llave).
  final Map<int, GlobalKey> _llaves = {};

  /// Versículo recién elegido: se remarca un momento.
  int? _destacado;
  Timer? _quitarDestacado;

  /// Un capítulo cuenta como leído si estuvo abierto el tiempo que dice el
  /// servidor Y se bajó hasta el final: queda marcado y, si todavía quedan
  /// Lámparas por leer hoy, da una.
  Timer? _readTimer;
  LecturaEnCurso? _lectura;
  bool _granted = false;

  @override
  void initState() {
    super.initState();
    _load(versiculo: widget.versiculoInicial);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(prepararEstudio(context));
    });
  }

  @override
  void dispose() {
    _readTimer?.cancel();
    _quitarDestacado?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  /// Lleva la pantalla hasta el versículo [n] y lo remarca.
  Future<void> _irA(int n) async {
    await _verses;
    // Un cuadro para que los versículos ya estén dibujados.
    await WidgetsBinding.instance.endOfFrame;
    final destino = _llaves[n]?.currentContext;
    if (!mounted || destino == null) return;
    setState(() => _destacado = n);
    if (!destino.mounted) return;
    await Scrollable.ensureVisible(
      destino,
      alignment: 0.2,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
    _quitarDestacado?.cancel();
    _quitarDestacado = Timer(const Duration(milliseconds: 2500), () {
      if (mounted) setState(() => _destacado = null);
    });
  }

  /// Elegir a qué versículo ir.
  Future<void> _elegirVersiculo() async {
    final versos = await _verses;
    if (!mounted || versos.isEmpty) return;
    final e = EstiloBiblia.de(context);
    final n = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  Interfaz.f(
                    'bible.bible_reader_screen.que_versiculo',
                    '{1} {2} · ¿qué versículo?',
                    [_book.name, _chapter],
                  ),
                  style: e.titulo,
                ),
              ),
              Flexible(
                child: GridView.count(
                  crossAxisCount: 6,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  shrinkWrap: true,
                  children: [
                    for (final v in versos)
                      Material(
                        color: const Color(0xFFFBF6EA),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: e.borde, width: e.anchoBorde),
                        ),
                        child: BotonServidor(
                          id: 'bible.bible_reader_screen.toque_toque',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => Navigator.pop(context, v.number),
                            child: Center(
                              child: Text(
                                '${v.number}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: e.texto,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (n != null) await _irA(n);
  }

  /// Favorito del capítulo entero (tocar); mantener para color o nota.
  void _favoritoCapitulo() {
    final estudio = EstudioBiblia.instancia;
    final m = estudio.marca(_book.id, _chapter, 0);
    final nueva =
        m?.con(favorito: !m.favorito) ??
        MarcaBiblia(
          libro: _book.id,
          capitulo: _chapter,
          versiculo: 0,
          favorito: true,
          actualizada: DateTime.now(),
        );
    unawaited(estudio.guardar(nueva));
    showGameToast(
      context,
      nueva.favorito
          ? Interfaz.f(
              'bible.bible_reader_screen.quedo_en_favoritos',
              '{1} {2} quedó en favoritos.',
              [_book.name, _chapter],
            )
          : Interfaz.f(
              'bible.bible_reader_screen.salio_de_favoritos',
              '{1} {2} salió de favoritos.',
              [_book.name, _chapter],
            ),
    );
  }

  /// Otra versión: mismo capítulo (las marcas siguen en su lugar).
  Future<void> _cambiarVersion() async {
    final nueva = await elegirVersion(context, _repo.translation);
    if (nueva == null || !mounted) return;
    setState(() {
      _repo = nueva;
      _load();
    });
  }

  Future<void> _menuVersiculo(BibleVerse v) => mostrarMenuMarca(
    context,
    libro: _book.id,
    nombreLibro: _book.name,
    capitulo: _chapter,
    versiculo: v.number,
    texto: v.text,
    version: widget.repository.translation.name,
  );

  Future<void> _startReadTimer() async {
    _readTimer?.cancel();
    _granted = false;
    _escuchado = false;
    final app = AppScope.of(context);
    final ref = '${_book.id}:$_chapter';
    if (app.capitulosLeidos.contains(ref)) {
      _lectura = null;
      return;
    }
    final lectura = await app.empezarLectura('capitulo', ref);
    if (!mounted || ref != '${_book.id}:$_chapter') return;
    _lectura = lectura;
    // Se revisa cada pocos segundos: tiempo suficiente y llegó al final.
    _readTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _maybeRead(),
    );
  }

  /// Se escuchó el capítulo entero con el botón «Escuchar»: cuenta como leído
  /// aunque no se haya bajado hasta el final.
  bool _escuchado = false;

  bool get _atEnd {
    if (!_scroll.hasClients) return false;
    final p = _scroll.position;
    return p.maxScrollExtent - p.pixels < 120;
  }

  Future<void> _maybeRead() async {
    final lectura = _lectura;
    if (_granted || !mounted || lectura == null) return;
    final tiempo = Duration(seconds: lectura.segundos);
    if (DateTime.now().difference(lectura.empezo) < tiempo) return;
    if (!_atEnd && !_escuchado) return;
    _granted = true;
    _readTimer?.cancel();
    final premio = await AppScope.of(context).terminarLectura(lectura);
    if (!mounted) return;
    showGameToast(context, switch (premio) {
      PremioLectura.lampara => Interfaz.t(
        'bible.bible_reader_screen.leiste_un_capitulo_ganaste_una_lampara',
        '¡Leíste un capítulo! Ganaste una Lámpara.',
      ),
      PremioLectura.pendiente => Interfaz.t(
        'bible.bible_reader_screen.leiste_un_capitulo_tu_lampara_llega',
        '¡Leíste un capítulo! Tu Lámpara llega cuando haya conexión.',
      ),
      PremioLectura.ninguno => Interfaz.t(
        'bible.bible_reader_screen.capitulo_marcado_como_leido',
        'Capítulo marcado como leído.',
      ),
    }, icon: LamparaIcon(size: 36, lit: premio != PremioLectura.ninguno));
  }

  void _load({int? versiculo}) {
    _verses = _repo.chapter(_book.id, _chapter);
    _llaves.clear();
    _destacado = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppScope.of(context).preferences
          .setBibleLastRead('${_book.id}:$_chapter');
      if (_scroll.hasClients) _scroll.jumpTo(0);
      unawaited(_startReadTimer());
      if (versiculo != null) unawaited(_irA(versiculo));
    });
  }

  Future<void> _go(int delta) async {
    var chapter = _chapter + delta;
    var book = _book;
    if (chapter < 1 || chapter > book.chapters) {
      final books = await _repo.books();
      final i = books.indexWhere((b) => b.id == book.id) + (delta > 0 ? 1 : -1);
      if (i < 0 || i >= books.length) return;
      book = books[i];
      chapter = delta > 0 ? 1 : book.chapters;
    }
    setState(() {
      _book = book;
      _chapter = chapter;
      _load();
    });
  }

  void _showCredit() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(
          _repo.translation.name,
          style: TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          _repo.translation.credit,
          style: TextStyle(color: AppColors.textPrimary),
        ),
        actions: [
          BotonServidor(
            id: 'bible.bible_reader_screen.cerrar',
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                Interfaz.t('bible.bible_reader_screen.cerrar_2', 'Cerrar'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = AppScope.of(context).preferences;
    final e = EstiloBiblia.de(context);
    final estudio = EstudioBiblia.instancia;
    return AyudaAlEntrar(
      clave: 'lectura',
      child: Scaffold(
        backgroundColor: EstiloBiblia.papel,
        appBar: AppBar(
          backgroundColor: EstiloBiblia.papel,
          foregroundColor: e.texto,
          surfaceTintColor: Colors.transparent,
          title: Text(
            '${_book.name} $_chapter',
            style: TextStyle(color: e.texto, fontWeight: FontWeight.w800),
          ),
          actions: [
            const BotonAyuda(clave: 'lectura'),

            PopupMenuButton<double>(
              tooltip: Interfaz.t(
                'bible.bible_reader_screen.tamano_de_letra',
                'Tamaño de letra',
              ),
              icon: Icon(Icons.text_fields),
              color: Colors.white,
              onSelected: (d) => prefs.setBibleFontSize(
                (prefs.bibleFontSize + d).clamp(14, 34),
              ),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 2,
                  child: Text(
                    Interfaz.t(
                      'bible.bible_reader_screen.letra_mas_grande',
                      'Letra más grande',
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: -2,
                  child: Text(
                    Interfaz.t(
                      'bible.bible_reader_screen.letra_mas_chica',
                      'Letra más chica',
                    ),
                  ),
                ),
              ],
            ),
            // Escuchar el capítulo (se calla al cambiar de capítulo o salir).
            FutureBuilder<List<BibleVerse>>(
              future: _verses,
              builder: (context, snap) {
                final versos = snap.data;
                if (versos == null || versos.isEmpty) {
                  return const SizedBox.shrink();
                }
                return BotonLeer(
                  alTerminar: () => _escuchado = true,
                  texto: [
                    Interfaz.f(
                      'bible.bible_reader_screen.capitulo',
                      '{1}, capítulo {2}.',
                      [_book.name, _chapter],
                    ),
                    for (final v in versos) '${v.number}. ${v.text}',
                  ].join(' '),
                );
              },
            ),
            BotonServidor(
              id: 'bible.bible_reader_screen.boton_2',
              child: TextButton(
                onPressed: _cambiarVersion,
                child: Text(
                  _repo.translation.abbreviation,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: e.acento,
                  ),
                ),
              ),
            ),
            BotonServidor(
              id: 'bible.bible_reader_screen.ir_a',
              child: TextButton(
                onPressed: _elegirVersiculo,
                child: Text(
                  Interfaz.t('bible.bible_reader_screen.ir_a_2', 'Ir a'),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: e.acento,
                  ),
                ),
              ),
            ),
            // Favorito del capítulo (mantener: color o nota del capítulo).
            ListenableBuilder(
              listenable: estudio,
              builder: (context, _) {
                final fav =
                    estudio.marca(_book.id, _chapter, 0)?.favorito ?? false;
                return Semantics(
                  button: true,
                  selected: fav,
                  label: Interfaz.t(
                    'bible.bible_reader_screen.capitulo_favorito',
                    'Capítulo favorito',
                  ),
                  child: BotonServidor(
                    id: 'bible.bible_reader_screen.toque_toque_2',
                    child: GestureDetector(
                      onTap: _favoritoCapitulo,
                      onLongPress: () => mostrarMenuMarca(
                        context,
                        libro: _book.id,
                        nombreLibro: _book.name,
                        capitulo: _chapter,
                        versiculo: 0,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Opacity(
                          opacity: fav ? 1 : 0.35,
                          child: const SizedBox(
                            width: 28,
                            height: 28,
                            child: GameImage(imagenFavorito),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
        body: FutureBuilder<List<BibleVerse>>(
          future: _verses,
          builder: (context, snap) {
            final verses = snap.data;
            if (snap.hasError) {
              // La versión elegida todavía no se descargó y no hay internet.
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        Interfaz.f(
                          'bible.bible_reader_screen.se_descarga_una_sola_vez_con',
                          '{1} se descarga una sola vez con internet. Mientras tanto puedes leer la que viene en el juego.',
                          [_repo.translation.name],
                        ),
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 17, color: e.texto),
                      ),
                      const SizedBox(height: 16),
                      AppButton(
                        id: 'bible.bible_reader_screen.boton',
                        label: Interfaz.f(
                          'bible.bible_reader_screen.leer_la',
                          'Leer la {1}',
                          [BibleTranslation.vbl.abbreviation],
                        ),
                        color: PlayfulColors.green,
                        compact: true,
                        onPressed: () => setState(() {
                          _repo = BibleRepository();
                          _load();
                        }),
                      ),
                    ],
                  ),
                ),
              );
            }
            if (verses == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListenableBuilder(
              listenable: Listenable.merge([prefs, estudio]),
              builder: (context, _) {
                final size = prefs.bibleFontSize;
                return SingleChildScrollView(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final v in verses)
                        VersiculoVista(
                          key: _llaves.putIfAbsent(v.number, GlobalKey.new),
                          numero: v.number,
                          texto: v.text,
                          tamano: size,
                          marca: estudio.marca(_book.id, _chapter, v.number),
                          destacar: _destacado == v.number,
                          onTap: () => _menuVersiculo(v),
                        ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              id: 'bible.bible_reader_screen.anterior',
                              label: Interfaz.t(
                                'bible.bible_reader_screen.anterior_2',
                                'Anterior',
                              ),
                              color: PlayfulColors.blue,
                              compact: true,
                              onPressed: () => _go(-1),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AppButton(
                              id: 'bible.bible_reader_screen.siguiente',
                              label: Interfaz.t(
                                'bible.bible_reader_screen.siguiente_2',
                                'Siguiente',
                              ),
                              color: PlayfulColors.green,
                              compact: true,
                              onPressed: () => _go(1),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      BotonServidor(
                        id: 'bible.bible_reader_screen.toque_toque_3',
                        child: GestureDetector(
                          onTap: _showCredit,
                          child: Text(
                            '${_repo.translation.name} '
                            '(${_repo.translation.abbreviation}) · '
                            '${_repo.translation.license}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
