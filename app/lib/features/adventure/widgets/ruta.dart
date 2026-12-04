// Rastro del viaje: la línea de puntitos por donde ya pasaste.
part of '../world_map_screen.dart';

/// Camino suave que pasa por todos los puntos. Con solo dos, una curva leve
/// (como las rutas de viaje de los mapas).
Path caminoSuave(List<Offset> pts, {double curva = 0.15}) {
  final path = Path();
  if (pts.isEmpty) return path;
  path.moveTo(pts.first.dx, pts.first.dy);
  if (pts.length == 2) {
    final d = pts[1] - pts[0];
    final normal = Offset(-d.dy, d.dx) / (d.distance == 0 ? 1 : d.distance);
    final ctrl =
        Offset.lerp(pts[0], pts[1], 0.5)! + normal * d.distance * curva;
    path.quadraticBezierTo(ctrl.dx, ctrl.dy, pts[1].dx, pts[1].dy);
    return path;
  }
  // Con puntos de paso: pasa cerca de cada uno, sin esquinas.
  for (var i = 1; i < pts.length - 1; i++) {
    final mid = Offset.lerp(pts[i], pts[i + 1], 0.5)!;
    final fin = i == pts.length - 2 ? pts[i + 1] : mid;
    path.quadraticBezierTo(pts[i].dx, pts[i].dy, fin.dx, fin.dy);
  }
  return path;
}

/// Tramos ya recorridos, en orden y sin repetir: si el viaje vuelve por un
/// camino que ya tiene línea, no se dibuja otra encima.
List<List<Offset>> tramosRecorridos(
  List<Offset> lugares,
  List<List<Offset>> caminos,
  int hasta,
) {
  final vistos = <String>{};
  String clave(Offset o) => '${o.dx.round()},${o.dy.round()}';
  final tramos = <List<Offset>>[];
  for (var k = 1; k <= hasta && k < lugares.length; k++) {
    final a = clave(lugares[k - 1]), b = clave(lugares[k]);
    if (a == b) continue;
    final par = a.compareTo(b) < 0 ? '$a|$b' : '$b|$a';
    if (!vistos.add(par)) continue;
    tramos.add([lugares[k - 1], ...caminos[k], lugares[k]]);
  }
  return tramos;
}

/// La línea de puntitos quieta por donde ya pasó el jugador.
class _RastroPainter extends CustomPainter {
  _RastroPainter(this.tramos);

  final List<List<Offset>> tramos;

  @override
  void paint(Canvas canvas, Size size) {
    final borde = Paint()
      ..color = PlayfulColors.outline.withValues(alpha: 0.75);
    final punto = Paint()..color = const Color(0xFFFFF4DC);
    for (final t in tramos) {
      for (final m in caminoSuave(t).computeMetrics()) {
        for (var d = 10.0; d < m.length - 6; d += 14) {
          final p = m.getTangentForOffset(d)?.position;
          if (p == null) continue;
          canvas.drawCircle(p, 3.6, borde);
          canvas.drawCircle(p, 2.3, punto);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_RastroPainter old) => !_iguales(old.tramos, tramos);
}

bool _iguales(List<List<Offset>> a, List<List<Offset>> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (!_mismos(a[i], b[i])) return false;
  }
  return true;
}

bool _mismos(List<Offset> a, List<Offset> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
