import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/content/juegos_datos.dart';
import '../../core/sound/sonidos.dart';
import '../../core/ui/economy_icons.dart';

/// Lo que se junta de la economía en los juegos de la parada: la espiga y
/// el talento oficiales del juego (los mismos dibujos de la billetera). Lo
/// juntado se suma al terminar la parada, con tope del servidor
/// (economia.paradas.recoleccion).
enum Juntable { espiga, talento }

/// Avisa que se juntó algo (la parada lo anota en su prueba).
typedef AlJuntar = void Function(Juntable que);

abstract final class Juntables {
  /// Qué tan seguido sale cada uno (juegos.json → recolectar: espiga,
  /// talento). Talentos, pocos.
  static Map<Juntable, double> get _pesos {
    final m = JuegosDatos.mapa('recolectar');
    double peso(String k, double d) => (m[k] as num?)?.toDouble() ?? d;
    return {
      Juntable.espiga: math.max(0, peso('espiga', 12)),
      Juntable.talento: math.max(0, peso('talento', 1)),
    };
  }

  /// Dibujos del contenido que en realidad son la espiga o el talento
  /// (juegos.json → recolectar.alias: «premios/espigas»: «espiga»...): se
  /// muestran con el dibujo oficial y se juntan de verdad.
  static Juntable? deDibujo(String asset) =>
      switch (JuegosDatos.mapa('recolectar.alias')[asset]) {
        'espiga' => Juntable.espiga,
        'talento' => Juntable.talento,
        _ => null,
      };

  /// Uno al azar según los pesos.
  static Juntable sortear(math.Random rnd) {
    final p = _pesos;
    final total = p.values.fold<double>(0, (a, b) => a + b);
    if (total <= 0) return Juntable.espiga;
    var r = rnd.nextDouble() * total;
    for (final e in p.entries) {
      r -= e.value;
      if (r <= 0) return e.key;
    }
    return Juntable.espiga;
  }

  /// Suena al juntarlo (los sonidos se cambian desde el servidor).
  static void sonar(Juntable que) => unawaited(
    Sonidos.instance.tocar(que == Juntable.talento ? 'moneda' : 'espiga'),
  );

  /// El dibujo oficial.
  static Widget icono(Juntable que, double size) => que == Juntable.talento
      ? TalentoIcon(size: size)
      : EspigaIcon(size: size);
}
