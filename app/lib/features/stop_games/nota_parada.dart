/// La nota de una parada a partir del detalle de sus pruebas.
///
/// El que manda es el servidor (`_parada_nota` en la base, con las exigencias
/// en `app_config` → `aventura.aprobar`). Esta copia existe para dos cosas y
/// nada más: mostrar el resultado en el momento, sin esperar la respuesta, y
/// poder jugar sin conexión. Si las dos no coinciden, vale la del servidor,
/// que es la que mueve el mapa.
library;

/// Pruebas que se miran y no se juegan: no suman nota ni tapan un fracaso.
const noPuntuan = {'historia'};

/// Cada prueba que puntúa tiene que llegar por lo menos a esto.
const minimoPrueba = 1;

/// Y la parada entera tiene que llegar por lo menos a esto.
const minimoEstrellas = 1;

/// Devuelve de 0 a 3 estrellas. Con 0 la parada no se aprueba.
///
/// Cada prueba llega como `{'j': tipo, 'e': estrellas}`.
int notaDeLaParada(List<Map<String, Object>> pruebas) {
  var suma = 0;
  var cuantas = 0;
  for (final p in pruebas) {
    if (noPuntuan.contains(p['j'])) continue;
    final estrellas = ((p['e'] as int?) ?? 0).clamp(0, 3);
    // Una sola prueba por debajo del mínimo voltea la parada entera: así no
    // se puede fallar todo y pasar porque otra prueba salió bien.
    if (estrellas < minimoPrueba) return 0;
    suma += estrellas;
    cuantas++;
  }
  // Parada sin ninguna prueba que puntúe (solo historia): se aprueba.
  if (cuantas == 0) return minimoEstrellas;
  // Hacia abajo, no redondeado: 2 de 3 pruebas bien no es «casi todo bien».
  final nota = suma ~/ cuantas;
  return nota < minimoEstrellas ? 0 : nota;
}
