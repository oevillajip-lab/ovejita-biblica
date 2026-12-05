import '../../../core/guias/ayuda_al_entrar.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/errores/errores.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_background.dart';
import '../../../core/ui/nav_buttons.dart';
import '../bible_reader_screen.dart';
import '../bible_repository.dart';
import '../elegir_version.dart';
import '../estudio/estilo_biblia.dart';
import 'buscador_biblia.dart';
import 'texto_resaltado.dart';
import '../../../core/interfaz/boton_servidor.dart';
import '../../../core/interfaz/interfaz.dart';
import '../../../core/interfaz/pantalla_servidor.dart';

/// Buscar una palabra o frase en la Biblia (en la versión elegida, que se
/// puede cambiar aquí mismo). Resultados en orden bíblico, por libro, con
/// la cantidad al lado.
class BuscadorScreen extends StatefulWidget {
  const BuscadorScreen({super.key, required this.repository});

  final BibleRepository repository;

  @override
  State<BuscadorScreen> createState() => _BuscadorScreenState();
}

class _BuscadorScreenState extends State<BuscadorScreen> {
  late BibleRepository _repo = widget.repository;
  final _texto = TextEditingController();
  bool _similares = false;
  Alcance _alcance = Alcance.toda;
  Future<Busqueda>? _busqueda;
  Timer? _espera;

  /// Cuántos versículos se ven de cada libro (de a 50).
  final _visibles = <String, int>{};

  static const _deA = 50;

  @override
  void dispose() {
    _espera?.cancel();
    _texto.dispose();
    super.dispose();
  }

  void _buscarPronto() {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 450), _buscar);
  }

  void _buscar() {
    if (!mounted) return;
    setState(() {
      _visibles.clear();
      _busqueda = BuscadorBiblia.buscar(
        _repo,
        _texto.text,
        similares: _similares,
        alcance: _alcance,
      );
    });
  }

  Future<void> _cambiarVersion() async {
    final nueva = await elegirVersion(context, _repo.translation);
    if (nueva == null || !mounted) return;
    setState(() => _repo = nueva);
    if (_texto.text.trim().isNotEmpty) _buscar();
  }

  void _abrir(Encontrado r) => unawaited(
    Navigator.of(context).push(
      RutaServidor<void>(
        builder: (_) => BibleReaderScreen(
          repository: _repo,
          book: r.libro,
          chapter: r.capitulo,
          versiculoInicial: r.versiculo,
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final e = EstiloBiblia.de(context);
    final playful = AppStyleData.of(context).isPlayful;
    return AyudaAlEntrar(
      clave: 'buscador',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'buscador.buscador_screen.buscar_en_la_biblia',
                    'Buscar en la Biblia',
                  ),
                  showHome: false,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _texto,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          onChanged: (_) => _buscarPronto(),
                          onSubmitted: (_) => _buscar(),
                          decoration: InputDecoration(
                            hintText: Interfaz.t(
                              'buscador.buscador_screen.palabra_o_frase_entre_comill',
                              'Palabra o "frase entre comillas"',
                            ),
                            filled: true,
                            fillColor: Colors.white,
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        label: Text(_repo.translation.abbreviation),
                        avatar: const Icon(Icons.swap_horiz, size: 18),
                        onPressed: _cambiarVersion,
                      ),
                    ],
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text(
                          Interfaz.t(
                            'buscador.buscador_screen.similares',
                            'Similares',
                          ),
                        ),
                        selected: _similares,
                        onSelected: (v) {
                          setState(() => _similares = v);
                          _buscar();
                        },
                      ),
                      const SizedBox(width: 8),
                      for (final (a, t) in [
                        (
                          Alcance.toda,
                          Interfaz.t('buscador.buscador_screen.toda', 'Toda'),
                        ),
                        (
                          Alcance.antiguo,
                          Interfaz.t(
                            'buscador.buscador_screen.antiguo_t',
                            'Antiguo T.',
                          ),
                        ),
                        (
                          Alcance.nuevo,
                          Interfaz.t(
                            'buscador.buscador_screen.nuevo_t',
                            'Nuevo T.',
                          ),
                        ),
                      ]) ...[
                        ChoiceChip(
                          label: Text(t),
                          selected: _alcance == a,
                          onSelected: (_) {
                            setState(() => _alcance = a);
                            _buscar();
                          },
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: _busqueda == null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              Interfaz.t(
                                'buscador.buscador_screen.escribe_una_palabra_por_ejemplo_amor',
                                'Escribe una palabra, por ejemplo «amor», y verás todos los versículos donde aparece.',
                              ),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: playful ? 18 : 16,
                                color: TextoFondo.suave(context),
                              ),
                            ),
                          ),
                        )
                      : FutureBuilder<Busqueda>(
                          future: _busqueda,
                          builder: (context, snap) {
                            if (snap.hasError) {
                              Errores.anotar(
                                snap.error!,
                                snap.stackTrace,
                                'buscador.buscar',
                              );
                              return Center(
                                child: Text(
                                  Interfaz.t(
                                    'buscador.buscador_screen.no_se_pudo_buscar_en_esta_ve',
                                    'No se pudo buscar en esta versión.',
                                  ),
                                  style: TextStyle(
                                    color: TextoFondo.suave(context),
                                  ),
                                ),
                              );
                            }
                            final b = snap.data;
                            if (b == null) {
                              return const Center(
                                child: CircularProgressIndicator(),
                              );
                            }
                            return _resultados(b, e);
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

  Widget _resultados(Busqueda b, EstiloBiblia e) {
    final n = b.encontrados.length;
    final aviso = b.aviso;
    // Palabra muy común sola: solo la cantidad y el consejo.
    final soloCantidad = aviso != null && n > 0;
    final porLibro = <String, List<Encontrado>>{};
    for (final r in b.encontrados) {
      (porLibro[r.libro.id] ??= []).add(r);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Text(
          '«${_texto.text.trim()}» · $n ${n == 1 ? 'resultado' : 'resultados'}',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w900,
            color: TextoFondo.fuerte(context),
          ),
        ),
        if (aviso != null) ...[
          const SizedBox(height: 6),
          Text(aviso, style: TextStyle(color: TextoFondo.suave(context))),
        ],
        const SizedBox(height: 8),
        if (!soloCantidad)
          for (final entrada in porLibro.entries)
            _libro(entrada.key, entrada.value, b.palabras, e),
      ],
    );
  }

  Widget _libro(
    String id,
    List<Encontrado> lista,
    Set<String> palabras,
    EstiloBiblia e,
  ) {
    final visibles = _visibles[id] ?? _deA;
    return Card(
      color: Colors.white,
      child: ExpansionTile(
        title: Text(
          '${lista.first.libro.name} (${lista.length})',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        children: [
          for (final r in lista.take(visibles))
            ListTile(
              onTap: () => _abrir(r),
              title: Text(
                '${r.libro.name} ${r.capitulo}:${r.versiculo}'
                '${r.porSinonimo ? ' (sinónimo)' : ''}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: AppColors.gold,
                ),
              ),
              subtitle: TextoResaltado(
                texto: r.texto,
                palabras: palabras,
                estilo: TextStyle(
                  fontSize: 16,
                  height: 1.4,
                  color: AppColors.textPrimary,
                ),
                resalte: e.resalte,
              ),
            ),
          if (lista.length > visibles)
            BotonServidor(
              id: 'buscador.buscador_screen.boton',
              child: TextButton(
                onPressed: () =>
                    setState(() => _visibles[id] = visibles + _deA),
                child: Text(
                  Interfaz.f(
                    'buscador.buscador_screen.ver_mas',
                    'Ver más ({1})',
                    [lista.length - visibles],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
