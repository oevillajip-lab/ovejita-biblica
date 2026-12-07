/// De qué está hecha una parada: la lista de actividades, en orden.
///
/// La arma el servidor (`aventura.parada.secuencia` en app_config), así se
/// alarga o se acorta una parada sin compilar la app. Cada actividad es una
/// pregunta o un juego:
///
///   pregunta -> una ronda de preguntas
///   juego    -> el juego que toque de la rueda de esa parada
///
/// Con `pregunta ×6, juego, pregunta ×5, juego` una parada pasa de durar
/// tres pruebas a durar trece, y el avance se guarda actividad por
/// actividad, así se puede salir en la mitad y volver después.
library;

/// Las dos cosas que puede ser una actividad.
enum Actividad {
  pregunta,
  juego;

  static Actividad? desde(Object? v) => switch (v) {
    'pregunta' || 'preguntas' || 'trivia' => Actividad.pregunta,
    'juego' || 'juegos' => Actividad.juego,
    _ => null,
  };
}

/// Lo que se hace en una parada, de principio a fin.
class SecuenciaParada {
  const SecuenciaParada(this.actividades);

  final List<Actividad> actividades;

  int get largo => actividades.length;

  /// Lo de siempre, por si el servidor no dice nada: lo que hacía la app
  /// antes de que la secuencia existiera.
  static const basica = SecuenciaParada([
    Actividad.pregunta,
    Actividad.pregunta,
    Actividad.juego,
  ]);

  /// Lee la secuencia del modo pedido («adultos» o «ninos»).
  ///
  /// Una lista vacía o mal escrita no deja la parada sin nada que hacer: en
  /// ese caso vale la de siempre.
  static SecuenciaParada desdeJson(Object? config, String modo) {
    final parada = config is Map ? config['parada'] : null;
    final todas = parada is Map ? parada['secuencia'] : null;
    final lista = todas is Map ? todas[modo] : null;
    if (lista is! List) return basica;
    final actividades = [
      for (final a in lista)
        if (Actividad.desde(a) case final act?) act,
    ];
    return actividades.isEmpty ? basica : SecuenciaParada(actividades);
  }
}
