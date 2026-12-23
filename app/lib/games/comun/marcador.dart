import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errores/errores.dart';
import '../../core/ui/numeros.dart';
import '../../core/ui/icono_juego.dart';

/// El puntaje de la partida de un minijuego. Cada juego avisa lo que hace
/// ([sumar]: 'bloque', 'espiga', 'fila'...) y el marcador lo convierte en
/// puntos con lo que vale cada cosa (app_config 'puntaje'). Al terminar, la
/// cuenta va al servidor, que vuelve a calcular los puntos con sus topes
/// por minuto: el ranking no se puede inflar desde el teléfono.
///
/// Hay una sola partida a la vez: lo maneja el marco de los minijuegos. Si
/// no hay partida (el mismo juego en un desafío o en una parada), [sumar] no
/// hace nada.
class Marcador extends ChangeNotifier {
  Marcador._();

  static final instancia = Marcador._();

  String? _juego;
  Map<String, int> _pesos = const {};
  final Map<String, int> _conteo = {};
  DateTime? _desde;
  DateTime? _hasta;

  /// Si se está jugando una partida con puntaje.
  bool get activo => _juego != null;

  /// Lo que se contó en la partida (cosa → cuántas).
  Map<String, int> get conteo => Map.unmodifiable(_conteo);

  /// Puntos de la partida (lo que vale cada cosa; las que no tienen valor
  /// no suman).
  int get puntos =>
      _conteo.entries.fold(0, (n, e) => n + e.value * (_pesos[e.key] ?? 0));

  /// Cuánto lleva la partida.
  Duration get tiempo {
    final desde = _desde;
    if (desde == null) return Duration.zero;
    return (_hasta ?? DateTime.now()).difference(desde);
  }

  /// Empieza la partida de [juego] con lo que vale cada cosa.
  void empezar(String juego, Map<String, int> pesos) {
    _juego = juego;
    _pesos = pesos;
    _conteo.clear();
    _desde = DateTime.now();
    _hasta = null;
    notifyListeners();
  }

  /// El juego terminó de cargar y recién ahora se puede jugar: el reloj
  /// vuelve a cero. Un juego web se baja la primera vez que se abre, y en el
  /// navegador eso puede tardar varios segundos; esa espera no es tiempo de
  /// juego. Sin esto el cronómetro ya marcaba 12 segundos con el juego
  /// todavía cargando.
  void relojDesdeAhora() {
    if (_juego == null || _hasta != null) return;
    _desde = DateTime.now();
    notifyListeners();
  }

  /// El juego hizo [n] veces [que] (rompió un bloque, juntó una espiga...).
  void sumar(String que, [int n = 1]) {
    if (_juego == null || n <= 0) return;
    _conteo[que] = (_conteo[que] ?? 0) + n;
    notifyListeners();
  }

  /// Termina la partida: devuelve la cuenta y los puntos.
  ({Map<String, int> conteo, int puntos}) cerrar() {
    final r = (conteo: Map<String, int>.of(_conteo), puntos: puntos);
    _hasta = DateTime.now();
    _juego = null;
    notifyListeners();
    return r;
  }

  /// Sale del juego sin terminar la partida.
  void soltar() {
    _juego = null;
    _conteo.clear();
    _desde = null;
    _hasta = null;
  }
}

/// «12:05» (o «1:02:05» en partidas larguísimas).
String relojDe(Duration d) {
  final h = d.inHours, m = d.inMinutes % 60, s = d.inSeconds % 60;
  String dos(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${dos(m)}:${dos(s)}' : '${d.inMinutes}:${dos(s)}';
}

/// La barra de arriba mientras se juega: los puntos (con todas sus cifras,
/// sin ceros adelante) y el tiempo de la partida.
class BarraMarcador extends StatefulWidget {
  const BarraMarcador({super.key});

  @override
  State<BarraMarcador> createState() => _BarraMarcadorState();
}

class _BarraMarcadorState extends State<BarraMarcador> {
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    _reloj = Timer.periodic(
      const Duration(seconds: 1),
      (_) => mounted ? setState(() {}) : null,
    );
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Marcador.instancia,
    builder: (context, _) {
      final m = Marcador.instancia;
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
        child: Row(
          children: [
            Expanded(
              child: _Chapa(
                icono: IconoJuego.copa,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  child: Text(
                    numeroCompleto(m.puntos),
                    key: ValueKey(m.puntos),
                    maxLines: 1,
                    style: _estilo,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _Chapa(
              icono: IconoJuego.reloj,
              child: Text(relojDe(m.tiempo), style: _estilo),
            ),
          ],
        ),
      );
    },
  );

  static const _estilo = TextStyle(
    fontSize: 18,
    fontWeight: FontWeight.w900,
    color: Color(0xFF3E2723),
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

class _Chapa extends StatelessWidget {
  const _Chapa({required this.icono, required this.child});

  /// Dibujo del juego (IconoJuego).
  final String icono;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    height: 38,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: const Color(0xF2FFFBF0),
      borderRadius: BorderRadius.circular(19),
      border: Border.all(color: const Color(0xFF5D4037), width: 2),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconoJuego(icono, size: 26),
        const SizedBox(width: 6),
        Flexible(
          child: FittedBox(fit: BoxFit.scaleDown, child: child),
        ),
      ],
    ),
  );
}

/// Mi récord de cada juego guardado en el teléfono: se ve aunque no haya
/// conexión. El del servidor (el que vale para el ranking) lo reemplaza
/// cuando llega.
abstract final class RecordLocal {
  static String _clave(String uid, String juego) => 'record:$uid:$juego';

  static Future<int> de(String uid, String juego) async {
    try {
      final p = await SharedPreferences.getInstance();
      return p.getInt(_clave(uid, juego)) ?? 0;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'marcador.record_local');
      return 0;
    }
  }

  /// Guarda [puntos] si es más alto que lo guardado. Devuelve el récord.
  static Future<int> anotar(String uid, String juego, int puntos) async {
    try {
      final p = await SharedPreferences.getInstance();
      final antes = p.getInt(_clave(uid, juego)) ?? 0;
      if (puntos > antes) await p.setInt(_clave(uid, juego), puntos);
      return puntos > antes ? puntos : antes;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'marcador.record_local');
      return puntos;
    }
  }
}
