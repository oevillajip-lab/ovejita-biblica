import 'package:material_ui/material_ui.dart';

import '../core/config/remote_config.dart';
import '../features/adventure/adventure_map.dart';
import 'comun/partida.dart';
import 'mayores/mayores_games.dart';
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
/// Todos los juegos son HTML (`juegos-html/<id>/`, escritos una sola vez) menos
/// los de preguntas (trivia y ¡A girar!) y la aventura, que se quedan en la
/// app. Una prueba (catalogo_test) falla si alguno se crea fuera de este
/// archivo.
abstract final class CatalogoJuegos {
  /// Los juegos escritos en la app, por id.
  static final Map<String, ArmarJuego> _propios = {
    // Preguntas (trivia y ¡A girar!): se quedan en la app.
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

  /// ¿Es un juego acostado? Donde se abra (minijuegos, desafíos o paradas) va
  /// a pantalla completa, con la pantalla girada sola (PantallaHorizontal).
  static bool esHorizontal(RemoteConfig config, String id) {
    final web = config.games[id]?.config['web'];
    return web is Map && web['horizontal'] == true;
  }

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
}
