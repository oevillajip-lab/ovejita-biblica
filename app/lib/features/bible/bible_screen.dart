import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/sound/musica.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/nav_buttons.dart';
import 'bible_reader_screen.dart';
import 'bible_repository.dart';
import 'progreso_biblia.dart';
import 'buscador/buscador_screen.dart';
import 'planes/planes_screen.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/numeros.dart';
import 'estudio/estudio_biblia.dart';
import 'estudio/estudio_screen.dart';
import 'estudio/versiculo_vista.dart';
import '../../core/ui/diseno.dart';
import 'elegir_version.dart';
import 'estudio/estilo_biblia.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';

/// La Biblia dentro de la app: elegir libro y capítulo. Funciona sin conexión.
class BibleScreen extends StatefulWidget {
  const BibleScreen({super.key});

  @override
  State<BibleScreen> createState() => _BibleScreenState();
}

class _BibleScreenState extends State<BibleScreen> {
  /// La versión elegida (mientras se lee el contenido, la de la app).
  BibleRepository _repo = BibleRepository();
  late Future<List<BibleBook>> _books = _repo.books();

  void _usar(BibleRepository repo) => setState(() {
    _repo = repo;
    _books = repo.books();
  });

  Future<void> _cambiarVersion() async {
    final nueva = await elegirVersion(context, _repo.translation);
    if (nueva != null && mounted) _usar(nueva);
  }

  bool _newTestament = false;

  // En la Biblia suena la música de las historias; al salir vuelve la de
  // fondo.
  @override
  void initState() {
    super.initState();
    unawaited(Musica.instance.entrar('historia'));
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      unawaited(prepararEstudio(context));
      final repo = await BibleRepository.elegida(
        AppScope.of(context).preferences,
      );
      if (mounted && repo.translation.id != _repo.translation.id) _usar(repo);
    });
  }

  void _abrirEstudio() => Navigator.of(
    context,
  ).push(RutaServidor<void>(builder: (_) => EstudioScreen(repository: _repo)));

  @override
  void dispose() {
    unawaited(Musica.instance.volverAlFondo());
    super.dispose();
  }

  void _openChapter(BibleBook book, int chapter) {
    Navigator.of(context).push(
      RutaServidor<void>(
        builder: (_) =>
            BibleReaderScreen(repository: _repo, book: book, chapter: chapter),
      ),
    );
  }

  Future<void> _pickChapter(BibleBook book) async {
    if (book.chapters == 1) return _openChapter(book, 1);
    final leidos = AppScope.of(context).capitulosLeidos;
    final chosen = await showModalBottomSheet<int>(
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
                    'bible.bible_screen.leidos',
                    '{1} · {2}/{3} leídos',
                    [book.name, _leidosDe(book, leidos), book.chapters],
                  ),
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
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
                    for (var c = 1; c <= book.chapters; c++)
                      // Leído: verde con tilde, como guía de lo que falta.
                      Material(
                        color: leidos.contains('${book.id}:$c')
                            ? const Color(0xFFE3F4E8)
                            : const Color(0xFFFBF6EA),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: leidos.contains('${book.id}:$c')
                                ? AppColors.success
                                : AppColors.goldSoft,
                          ),
                        ),
                        child: BotonServidor(
                          id: 'bible.bible_screen.toque_toque',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => Navigator.pop(context, c),
                            child: Stack(
                              children: [
                                Center(
                                  child: Text(
                                    '$c',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                if (leidos.contains('${book.id}:$c'))
                                  const Positioned(
                                    right: 2,
                                    top: 2,
                                    child: Icon(
                                      Icons.check_circle_rounded,
                                      size: 13,
                                      color: AppColors.success,
                                    ),
                                  ),
                              ],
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
    if (chosen != null && mounted) _openChapter(book, chosen);
  }

  /// Capítulos leídos de un libro.
  static int _leidosDe(BibleBook b, Set<String> leidos) =>
      leidos.where((r) => r.startsWith('${b.id}:')).length;

  Future<void> _continueReading(String last) async {
    final parts = last.split(':');
    final book = await _repo.book(parts.first);
    if (book != null && mounted) {
      _openChapter(book, int.tryParse(parts.last) ?? 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    final prefs = AppScope.of(context).preferences;
    final leidos = AppScope.of(context).capitulosLeidos;
    return AyudaAlEntrar(
      clave: 'biblia',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t('bible.bible_screen.biblia', 'Biblia'),
                  showHome: false,
                ),
                Expanded(
                  child: FutureBuilder<List<BibleBook>>(
                    future: _books,
                    builder: (context, snap) {
                      final books = snap.data;
                      if (snap.hasError && !_repo.translation.bundled) {
                        // La elegida todavía no se descargó y no hay
                        // internet: mientras tanto, la que viene en la app.
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) _usar(BibleRepository());
                        });
                      }
                      if (books == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final shown = books
                          .where((b) => b.newTestament == _newTestament)
                          .toList();
                      return ListenableBuilder(
                        listenable: prefs,
                        builder: (context, _) {
                          final last = prefs.bibleLastRead;
                          String? lastLabel;
                          if (last != null) {
                            final p = last.split(':');
                            final b = books
                                .where((x) => x.id == p.first)
                                .firstOrNull;
                            if (b != null) lastLabel = '${b.name} ${p.last}';
                          }
                          return ListView(
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                            children: [
                              if (lastLabel != null) ...[
                                AppButton(
                                  id: 'bible.bible_screen.boton',
                                  label: Interfaz.f(
                                    'bible.bible_screen.seguir_leyendo',
                                    'Seguir leyendo: {1}',
                                    [lastLabel],
                                  ),
                                  color: PlayfulColors.green,
                                  compact: true,
                                  icon: const Icon(Icons.menu_book_rounded),
                                  onPressed: () => _continueReading(last!),
                                ),
                                const SizedBox(height: 14),
                              ],
                              _BotonVersion(
                                version: _repo.translation,
                                onTap: _cambiarVersion,
                              ),
                              // Mi progreso de lectura (público o privado).
                              if (!AppScope.of(context).offline)
                                if (AppScope.of(context).auth.currentUser?.id
                                    case final yo?)
                                  ProgresoBiblia(pid: yo),
                              const SizedBox(height: 14),
                              // Mi estudio: lo marcado con colores,
                              // favoritos y notas.
                              ListenableBuilder(
                                listenable: EstudioBiblia.instancia,
                                builder: (context, _) {
                                  final n =
                                      EstudioBiblia.instancia.marcas.length;
                                  return AppButton(
                                    id: 'bible.bible_screen.boton_2',
                                    label: n == 0
                                        ? Interfaz.t(
                                            'bible.bible_screen.mi_estudio',
                                            'Mi estudio',
                                          )
                                        : Interfaz.f(
                                            'bible.bible_screen.mi_estudio_2',
                                            'Mi estudio · {1}',
                                            [numeroCorto(n)],
                                          ),
                                    color: PlayfulColors.purple,
                                    compact: true,
                                    icon: const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: GameImage(imagenFavorito),
                                    ),
                                    onPressed: _abrirEstudio,
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              AppButton(
                                id: 'bible.bible_screen.buscar_en_la_biblia',
                                label: Interfaz.t(
                                  'bible.bible_screen.buscar_en_la_biblia_2',
                                  'Buscar en la Biblia',
                                ),
                                color: PlayfulColors.blue,
                                compact: true,
                                icon: const Icon(Icons.search_rounded),
                                onPressed: () => Navigator.of(context).push(
                                  RutaServidor<void>(
                                    builder: (_) =>
                                        BuscadorScreen(repository: _repo),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              AppButton(
                                id: 'bible.bible_screen.planes_de_lectura',
                                label: Interfaz.t(
                                  'bible.bible_screen.planes_de_lectura_2',
                                  'Planes de lectura',
                                ),
                                color: PlayfulColors.orange,
                                compact: true,
                                icon: const Icon(Icons.event_note_outlined),
                                onPressed: () => Navigator.of(context).push(
                                  RutaServidor<void>(
                                    builder: (_) =>
                                        PlanesScreen(repository: _repo),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              _TestamentSwitch(
                                newTestament: _newTestament,
                                onChanged: (v) =>
                                    setState(() => _newTestament = v),
                              ),
                              const SizedBox(height: 14),
                              GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 2.8,
                                children: [
                                  for (final b in shown)
                                    Material(
                                      color: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                        side: BorderSide(
                                          color: playful
                                              ? PlayfulColors.outline
                                              : AppColors.goldSoft,
                                          width: playful ? 2.5 : 1,
                                        ),
                                      ),
                                      child: BotonServidor(
                                        id: 'bible.bible_screen.toque_toque_2',
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          onTap: () => _pickChapter(b),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                            ),
                                            child: Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    b.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color:
                                                          AppColors.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  '${_leidosDe(b, leidos)}/${b.chapters}',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        _leidosDe(b, leidos) ==
                                                            b.chapters
                                                        ? AppColors.success
                                                        : AppColors
                                                              .textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 20),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.92),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _repo.translation.credit,
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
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

class _TestamentSwitch extends StatelessWidget {
  const _TestamentSwitch({required this.newTestament, required this.onChanged});

  final bool newTestament;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    Widget tab(String label, bool value) {
      final selected = newTestament == value;
      return Expanded(
        child: BotonServidor(
          id: 'bible.bible_screen.toque_toque_3',
          child: GestureDetector(
            onTap: () => onChanged(value),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? (playful ? PlayfulColors.blue : AppColors.gold)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  // Contraste: blanco sobre color, oscuro sobre blanco.
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: playful ? PlayfulColors.outline : AppColors.goldSoft,
          width: playful ? 2.5 : 1,
        ),
      ),
      child: Row(
        children: [
          tab(
            Interfaz.t(
              'bible.bible_screen.antiguo_testamento',
              'Antiguo Testamento',
            ),
            false,
          ),
          tab(
            Interfaz.t(
              'bible.bible_screen.nuevo_testamento',
              'Nuevo Testamento',
            ),
            true,
          ),
        ],
      ),
    );
  }
}

/// «Versión: Nueva Biblia Viva (NBV)» — al tocarlo se elige otra.
class _BotonVersion extends StatelessWidget {
  const _BotonVersion({required this.version, required this.onTap});

  final BibleTranslation version;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final e = EstiloBiblia.de(context);
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(e.ninos ? 18 : 14),
        side: BorderSide(color: e.borde, width: e.anchoBorde),
      ),
      child: BotonServidor(
        id: 'bible.bible_screen.toque_cambiar',
        child: InkWell(
          borderRadius: BorderRadius.circular(e.ninos ? 18 : 14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              children: [
                Expanded(
                  child: TextoUnaLinea(
                    Interfaz.f(
                      'bible.bible_screen.version',
                      'Versión: {1} ({2})',
                      [version.name, version.abbreviation],
                    ),
                    estilo: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: e.texto,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  Interfaz.t('bible.bible_screen.cambiar', 'Cambiar'),
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: e.acento,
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
