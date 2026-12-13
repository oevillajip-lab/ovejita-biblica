import 'package:material_ui/material_ui.dart';

import '../core/config/remote_config.dart';
import '../features/adventure/adventure_map.dart';
import 'atrapar/atrapar_game.dart';
import 'carrera/carrera_game.dart';
import 'comun/game_kit.dart';
import 'comun/partida.dart';
import 'elegir/elegir_game.dart';
import 'encuentra/encuentra_game.dart';
import 'escena/escena_game.dart';
import 'figura/figura_game.dart';
import 'mayores/mayores_games.dart';
import 'oveja/oveja_game.dart';
import 'rebano/rebano_game.dart';
import 'toca/toca_game.dart';
import 'web/juego_web.dart';

export 'comun/partida.dart';

/// Cómo se arma un juego de la app para una partida.
typedef ArmarJuego = Widget Function(Partida p);

/// El catálogo único de juegos: el ÚNICO lugar donde se nombra un juego.
///
/// La lista de minijuegos, los desafíos y la aventura abren los juegos por su
/// id con [abrir]; nunca crean un juego por su cuenta. Si el servidor tiene
/// el juego en HTML (`games.config.web`), se abre ese; si no, el de la app.
/// Así un juego se pasa a HTML (o se cambia por otro) desde el servidor, en
/// todos lados a la vez, sin compilar.
///
/// Cada juego de la app está escrito una sola vez, acá abajo. Una prueba
/// (catalogo_test) falla si alguno se crea fuera de este archivo.
abstract final class CatalogoJuegos {
  /// Los juegos escritos en la app, por id.
  static final Map<String, ArmarJuego> _propios = {
    // Minijuegos.
    'rebano': (p) => RebanoGame(
      ageLevel: p.edad,
      startLevel: p.nivel,
      showIntro: p.modo == ModoPartida.libre,
      lampara: p.lampara,
      semilla: p.semilla,
      segundosDesafio: (p.desafio['segundos'] as num?)?.toInt() ?? 60,
      onRun: _correr(p),
      onDesafio: p.modo == ModoPartida.desafio ? p.alMarca : null,
    ),
    'figura': (p) => FiguraGame(
      ageLevel: p.edad,
      startLevel: p.nivel,
      showIntro: p.modo == ModoPartida.libre,
      onRun: _correr(p),
    ),
    'encuentra': (p) => EncuentraGame(
      ageLevel: p.edad,
      startLevel: p.nivel,
      showIntro: p.modo == ModoPartida.libre,
      onRun: _correr(p),
    ),
    // Juegos de los más chicos (hoy, en la aventura).
    'atrapar': (p) => AtraparGame(
      config: p.parada,
      easy: p.facil,
      challenge: p.dificil,
      characterId: p.personaje,
      onFinish: p.terminar,
      alJuntar: p.alJuntar,
    ),
    'carrera': (p) => CarreraGame(
      config: p.parada,
      easy: p.facil,
      challenge: p.dificil,
      characterId: p.personaje,
      onFinish: p.terminar,
      alJuntar: p.alJuntar,
    ),
    'elegir': (p) =>
        ElegirGame(config: p.parada, easy: p.facil, onFinish: p.terminar),
    'toca': (p) => TocaGame(level: p.edad, onFinish: p.terminar),
    'oveja': (p) => OvejaGame(
      level: p.edad,
      characterId: p.personaje,
      onFinish: p.terminar,
      alJuntar: p.alJuntar,
    ),
    'escena': (p) => switch (p.contexto['escena']) {
      final Escena e => EscenaGame(
        escena: e,
        level: p.edad,
        onFinish: p.terminar,
      ),
      _ => _sinJuego(p),
    },
    // De leer (grandes): ordenar los hechos y preguntas del mundo.
    'ordenar': (p) => OrdenarGame(
      events: [
        for (final e in p.contexto['eventos'] as List? ?? const [])
          if (e is String) e,
      ],
      seconds: (p.parada['segundos'] as num?)?.toInt() ?? 75,
      onFinish: p.terminar,
    ),
    'preguntas': (p) => TriviaStopGame(
      questions: [
        for (final q in p.contexto['preguntas'] as List? ?? const [])
          if (q is ZoneQuestion) q,
      ],
      books: [
        for (final b in p.contexto['libros'] as List? ?? const [])
          if (b is String) b,
      ],
      formats: [
        for (final f in p.parada['formatos'] as List? ?? const ['opciones'])
          if (f is String) f,
      ],
      count: (p.parada['cantidad'] as num?)?.toInt() ?? 3,
      seconds: (p.parada['segundos'] as num?)?.toInt() ?? 20,
      title: p.parada['titulo'] as String?,
      onFinish: p.terminar,
    ),
  };

  /// ¿El servidor tiene este juego en HTML?
  static bool esWeb(RemoteConfig config, String id) =>
      config.games[id]?.config['web'] is Map;

  /// ¿Hay un juego con este id (HTML del servidor o de la app)?
  static bool existe(RemoteConfig config, String id) =>
      esWeb(config, id) || _propios.containsKey(id);

  /// El juego [id] para la partida [p]: el HTML del servidor si lo hay; si
  /// no, el de la app. null si no existe.
  static Widget? abrir(RemoteConfig config, String id, Partida p) {
    if (config.games[id]?.config['web'] case final Map<String, dynamic> web) {
      return JuegoWeb(
        id: id,
        ajustes: web,
        partida: p,
        pantallaCompleta: web['horizontal'] == true,
      );
    }
    return _propios[id]?.call(p);
  }

  /// Los juegos de la app con lista propia de niveles (minijuegos).
  static RunFinished _correr(Partida p) =>
      p.alCorrer ??
      (
        stars, {
        required level,
        espigas = 0,
        talentos = 0,
        lamps = 0,
        datos = const {},
      }) => p.terminar(stars, datos: datos);

  /// Sin lo que el juego necesita (por ejemplo, un mundo sin escena para
  /// armar): la prueba pasa sola, sin trabar la parada.
  static Widget _sinJuego(Partida p) {
    WidgetsBinding.instance.addPostFrameCallback((_) => p.terminar(3));
    return const SizedBox.shrink();
  }
}
