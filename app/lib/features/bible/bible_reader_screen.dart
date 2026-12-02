import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/ui/economy_icons.dart';
import '../../core/ui/game_dialog.dart';

import '../../core/app_scope.dart';
import '../../core/app_state.dart';
import '../../core/theme/app_colors.dart';
import 'bible_repository.dart';
import '../../core/ui/glifo.dart';

/// Lectura de un capítulo. Fondo claro y letra oscura, con tamaño ajustable.
class BibleReaderScreen extends StatefulWidget {
  const BibleReaderScreen({
    super.key,
    required this.repository,
    required this.book,
    required this.chapter,
  });

  final BibleRepository repository;
  final BibleBook book;
  final int chapter;

  @override
  State<BibleReaderScreen> createState() => _BibleReaderScreenState();
}

class _BibleReaderScreenState extends State<BibleReaderScreen> {
  late BibleBook _book = widget.book;
  late int _chapter = widget.chapter;
  late Future<List<BibleVerse>> _verses;
  final _scroll = ScrollController();

  static const _paper = Color(0xFFFFFDF7);

  /// Un capítulo cuenta como leído si estuvo abierto el tiempo que dice el
  /// servidor Y se bajó hasta el final: queda marcado y, si todavía quedan
  /// Lámparas por leer hoy, da una.
  Timer? _readTimer;
  LecturaEnCurso? _lectura;
  bool _granted = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _readTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _startReadTimer() async {
    _readTimer?.cancel();
    _granted = false;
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

  bool get _atEnd {
    if (!_scroll.hasClients) return false;
    final p = _scroll.position;
    return p.maxScrollExtent - p.pixels < 120;
  }

  Future<void> _maybeRead() async {
    final lectura = _lectura;
    if (_granted || !mounted || lectura == null) return;
    final tiempo = Duration(seconds: lectura.segundos);
    if (DateTime.now().difference(lectura.empezo) < tiempo || !_atEnd) return;
    _granted = true;
    _readTimer?.cancel();
    final premio = await AppScope.of(context).terminarLectura(lectura);
    if (!mounted) return;
    showGameToast(context, switch (premio) {
      PremioLectura.lampara => '¡Leíste un capítulo! Ganaste una Lámpara.',
      PremioLectura.pendiente =>
        '¡Leíste un capítulo! Tu Lámpara llega cuando haya conexión.',
      PremioLectura.ninguno => 'Capítulo marcado como leído.',
    }, icon: LamparaIcon(size: 36, lit: premio != PremioLectura.ninguno));
  }

  void _load() {
    _verses = widget.repository.chapter(_book.id, _chapter);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppScope.of(context).preferences
          .setBibleLastRead('${_book.id}:$_chapter');
      if (_scroll.hasClients) _scroll.jumpTo(0);
      unawaited(_startReadTimer());
    });
  }

  Future<void> _go(int delta) async {
    var chapter = _chapter + delta;
    var book = _book;
    if (chapter < 1 || chapter > book.chapters) {
      final books = await widget.repository.books();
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
          widget.repository.translation.name,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        content: Text(
          widget.repository.translation.credit,
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final prefs = AppScope.of(context).preferences;
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: _paper,
        foregroundColor: AppColors.textPrimary,
        surfaceTintColor: Colors.transparent,
        title: Text(
          '${_book.name} $_chapter',
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        actions: [
          IconButton(
            tooltip: 'Letra más chica',
            icon: const GlifoIcon(Glifo.letraMenos),
            onPressed: () =>
                prefs.setBibleFontSize((prefs.bibleFontSize - 2).clamp(14, 34)),
          ),
          IconButton(
            tooltip: 'Letra más grande',
            icon: const GlifoIcon(Glifo.letraMas),
            onPressed: () =>
                prefs.setBibleFontSize((prefs.bibleFontSize + 2).clamp(14, 34)),
          ),
          IconButton(
            tooltip: 'Acerca de esta traducción',
            icon: const GlifoIcon(Glifo.info),
            onPressed: _showCredit,
          ),
        ],
      ),
      body: FutureBuilder<List<BibleVerse>>(
        future: _verses,
        builder: (context, snap) {
          final verses = snap.data;
          if (verses == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListenableBuilder(
            listenable: prefs,
            builder: (context, _) {
              final size = prefs.bibleFontSize;
              return ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        for (final v in verses) ...[
                          TextSpan(
                            text: '${v.number} ',
                            style: TextStyle(
                              fontSize: size * 0.62,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF8A6A1F),
                            ),
                          ),
                          TextSpan(text: '${v.text}  '),
                        ],
                      ],
                    ),
                    style: TextStyle(
                      fontSize: size,
                      height: 1.6,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _go(-1),
                          icon: const GlifoIcon(Glifo.anterior),
                          label: const Text('Anterior'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.gold,
                            foregroundColor: Colors.white,
                          ),
                          onPressed: () => _go(1),
                          icon: const GlifoIcon(Glifo.siguiente),
                          label: const Text('Siguiente'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '${widget.repository.translation.name} (${widget.repository.translation.abbreviation}) · CC BY-SA 4.0',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
