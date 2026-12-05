import 'dart:convert';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_state.dart';
import '../../core/errores/errores.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/resources/recursos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/rewards.dart';
import '../../core/ui/scene_text.dart';
import '../bible/bible_repository.dart';
import '../desafio/insignia.dart';
import '../mascot/mascot_avatar.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Si hoy es el cumpleaños del jugador, muestra el festejo una vez por año
/// (con el regalo, si el servidor se lo dio). Se llama al entrar al inicio.
Future<void> festejarSiEsCumple(BuildContext context, AppState state) async {
  final usuario = state.auth.currentUser?.id;
  if (usuario == null || state.offline) return;
  final anio = DateTime.now().year;
  final clave = 'cumple_festejado:$usuario:$anio';
  final prefs = await SharedPreferences.getInstance();
  if (prefs.getBool(clave) == true) return;
  Map<String, dynamic> r;
  try {
    r = await state.cumpleHoy();
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'cumple.consultar');
    return;
  }
  if (r['es_hoy'] != true || !context.mounted) return;
  await prefs.setBool(clave, true);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    RutaServidor<void>(
      fullscreenDialog: true,
      builder: (_) => CumpleScreen(
        state: state,
        regalo: r['regalo'] is Map
            ? Map<String, dynamic>.from(r['regalo'] as Map)
            : null,
      ),
    ),
  );
}

/// El saludo (contenido: assets/cumple/cumple.json) y un versículo.
class _Saludo {
  const _Saludo({
    required this.titulo,
    required this.mensaje,
    required this.boton,
    required this.regaloTexto,
    required this.versiculo,
    required this.referencia,
  });

  final String titulo;
  final String mensaje;
  final String boton;
  final String regaloTexto;
  final String? versiculo;
  final String? referencia;
}

/// Pantalla de festejo: «¡Feliz cumpleaños, nombre!», la ovejita
/// festejando, un versículo de dedicatoria, el regalo y «¡Gracias!».
class CumpleScreen extends StatefulWidget {
  const CumpleScreen({super.key, required this.state, this.regalo});

  final AppState state;
  final Map<String, dynamic>? regalo;

  @override
  State<CumpleScreen> createState() => _CumpleScreenState();
}

class _CumpleScreenState extends State<CumpleScreen> {
  Future<_Saludo>? _saludo;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _saludo ??= _cargar();
  }

  Future<_Saludo> _cargar() async {
    final nombre =
        widget.state.profile?.displayName ??
        widget.state.mascot?.name ??
        'amigo';
    Map<String, dynamic> j = const {};
    try {
      j = Map<String, dynamic>.from(
        jsonDecode(await Recursos.instance.texto('assets/cumple/cumple.json'))
            as Map,
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'cumple.contenido');
    }
    String poner(String? t, String porDefecto) =>
        (t ?? porDefecto).replaceAll('{nombre}', nombre);
    final refs = [for (final r in (j['versiculos'] as List?) ?? const []) '$r'];
    String? texto;
    String? referencia;
    if (refs.isNotEmpty) {
      final ref = refs[math.Random().nextInt(refs.length)];
      try {
        (texto, referencia) = await _versiculo(ref);
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'cumple.versiculo');
      }
    }
    return _Saludo(
      titulo: poner(
        j['titulo'] as String?,
        Interfaz.t(
          'cumple.cumple.feliz_cumpleanos_nombre',
          '¡Feliz cumpleaños, {nombre}!',
        ),
      ),
      mensaje: poner(
        j['mensaje'] as String?,
        Interfaz.t(
          'cumple.cumple.hoy_celebramos_que_dios_te_regalo',
          'Hoy celebramos que Dios te regaló un año más de vida.',
        ),
      ),
      boton:
          (j['boton'] as String?) ??
          Interfaz.t('cumple.cumple.gracias', '¡Gracias!'),
      regaloTexto:
          (j['regalo'] as String?) ??
          Interfaz.t(
            'cumple.cumple.tu_ovejita_te_regala',
            'Tu ovejita te regala:',
          ),
      versiculo: texto,
      referencia: referencia,
    );
  }

  /// «NUM:6:24-26» → texto de la versión elegida y «Números 6:24-26».
  Future<(String, String)> _versiculo(String ref) async {
    final partes = ref.split(':');
    final libro = partes[0];
    final capitulo = int.parse(partes[1]);
    final rango = partes[2].split('-');
    final desde = int.parse(rango.first);
    final hasta = int.parse(rango.last);
    final repo = await BibleRepository.elegida(widget.state.preferences);
    BibleRepository fuente = repo;
    List<BibleVerse> versos;
    try {
      versos = await repo.chapter(libro, capitulo);
    } catch (fallo, pila) {
      // La versión elegida todavía no se bajó: la que viene en el juego.
      Errores.anotar(fallo, pila, 'cumple.version');
      fuente = BibleRepository();
      versos = await fuente.chapter(libro, capitulo);
    }
    final texto = [
      for (final v in versos)
        if (v.number >= desde && v.number <= hasta) v.text,
    ].join(' ');
    final nombreLibro = (await fuente.book(libro))?.name ?? libro;
    final vers = desde == hasta ? '$desde' : '$desde-$hasta';
    return (texto, '$nombreLibro $capitulo:$vers');
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final playful = AppStyleData.of(context).isPlayful;
    final mascot = widget.state.mascot;
    final regalo = widget.regalo;
    int n(String k) => (regalo?[k] as num?)?.toInt() ?? 0;
    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: FutureBuilder<_Saludo>(
            future: _saludo,
            builder: (context, snap) {
              final s = snap.data;
              if (s == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                children: [
                  SceneText(
                    playful ? s.titulo.toUpperCase() : s.titulo,
                    fontSize: playful ? 30 : 24,
                  ),
                  const SizedBox(height: 10),
                  if (mascot != null)
                    Center(
                      child: MascotAvatar(
                        characterId: mascot.characterId,
                        mood: MascotMood.celebrating,
                        accessories: mascot.equippedAccessories,
                        size: 200,
                      ),
                    ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: e.tarjeta(destacar: true),
                    child: Column(
                      children: [
                        Text(
                          s.mensaje,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: e.texto,
                          ),
                        ),
                        if (s.versiculo != null) ...[
                          const SizedBox(height: 14),
                          Text(
                            '«${s.versiculo}»',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              height: 1.4,
                              fontStyle: FontStyle.italic,
                              color: e.texto,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            s.referencia ?? '',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (regalo != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: e.tarjeta(),
                      child: Column(
                        children: [
                          Text(s.regaloTexto, style: e.nombre),
                          const SizedBox(height: 8),
                          RewardRow(
                            espigas: n('espigas'),
                            talentos: n('talentos'),
                            lamps: n('lamparas'),
                            size: 24,
                            alignment: MainAxisAlignment.center,
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  AppButton(
                    id: 'cumple.boton',
                    label: s.boton,
                    color: PlayfulColors.green,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
