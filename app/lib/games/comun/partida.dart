import 'game_common.dart';
import 'game_kit.dart';
import 'juntables.dart';

/// Para qué se abre un juego: el minijuego de la lista, un turno de desafío
/// o una prueba de una parada de la aventura.
enum ModoPartida { libre, desafio, parada }

/// Todo lo que un juego necesita para una partida, venga de donde venga
/// (lista de minijuegos, desafíos, aventura). Lo arma quien abre el juego y
/// lo recibe el catálogo ([CatalogoJuegos]); el juego no sabe desde dónde lo
/// abrieron, solo el modo.
class Partida {
  const Partida({
    required this.modo,
    required this.edad,
    this.nivel = 1,
    this.semilla,
    this.desafio = const {},
    this.parada = const {},
    this.extras = const [],
    this.contexto = const {},
    this.personaje = 'ovejita',
    this.facil = false,
    this.dificil = false,
    this.mejoras = const {},
    this.lampara = false,
    this.alCorrer,
    this.alEstrellas,
    this.alMarca,
    this.alJuntar,
  });

  final ModoPartida modo;

  /// 0: 3 a 6 años · 1: 7 a 11 · 2: jóvenes · 3: adultos.
  final int edad;

  /// Nivel en el que empieza (minijuego).
  final int nivel;

  /// Desafío: la misma para los dos jugadores (misma partida).
  final int? semilla;

  /// Desafío: los ajustes del servidor para este juego
  /// (app_config desafios.minijuegos, el de este juego).
  final Map<String, dynamic> desafio;

  /// Parada: lo que pide la prueba (en JSON: parejas, segundos, dibujos,
  /// imagen, recorte, la config del juego del mundo…). Va tal cual a los
  /// juegos HTML.
  final Map<String, dynamic> parada;

  /// Dibujos de la app que el juego necesita además de los suyos (los de la
  /// parada): un juego HTML los recibe en su carpeta.
  final List<String> extras;

  /// Parada, solo para los juegos de la app: lo que no es JSON (preguntas
  /// del mundo, libros, escena para armar, títulos de las paradas).
  final Map<String, Object?> contexto;

  final String personaje;

  /// Parada: para los más chicos (más fácil) y la prueba final (más difícil).
  final bool facil;
  final bool dificil;

  /// Minijuego: mejoras compradas y lamparita escondida.
  final Map<String, int> mejoras;
  final bool lampara;

  /// Cómo termina, según el modo: minijuego (estrellas, nivel, premios),
  /// parada (estrellas) o desafío (la marca que compara el servidor).
  final RunFinished? alCorrer;
  final GameFinished? alEstrellas;
  final DesafioTerminado? alMarca;

  /// Parada: espigas o talentos juntados en el camino.
  final AlJuntar? alJuntar;

  /// Termina con estrellas, sea cual sea el modo (los juegos que solo dan
  /// estrellas).
  void terminar(int estrellas, {Map<String, int> datos = const {}}) {
    if (alEstrellas case final f?) return f(estrellas);
    if (alCorrer case final f?) {
      f(estrellas, level: estrellas > 0 ? nivel + 1 : nivel, datos: datos);
    }
  }
}
