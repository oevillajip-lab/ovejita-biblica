import '../interfaz/interfaz.dart';

/// Números que entran siempre en su lugar.
///
/// Hasta 9.999 se ve completo, con punto de miles («1.250»). Desde 10.000 se
/// abrevia para que un número grande no empuje ni tape al texto de al lado:
/// «20 mil», «125 mil», «1,2 M».
String numeroCorto(int n) {
  if (n < 0) return '-${numeroCorto(-n)}';
  if (n < 10000) return _conPuntos(n);
  if (n < 1000000) {
    final miles = n / 1000;
    return Interfaz.f('ui.numeros.mil', '{1} mil', [_decimal(miles)]);
  }
  final millones = n / 1000000;
  return '${_decimal(millones)} M';
}

/// El número entero con punto de miles («1.250.000»), sin abreviar: para
/// puntajes y récords, que se leen cifra por cifra.
String numeroCompleto(int n) => n < 0 ? '-${_conPuntos(-n)}' : _conPuntos(n);

/// «1.250» (punto de miles).
String _conPuntos(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

/// Un decimal solo si hace falta y si el número es chico: «1,2», «20»,
/// «125».
String _decimal(double v) {
  if (v >= 100) return _conPuntos(v.floor());
  final uno = (v * 10).floor() / 10;
  if (uno == uno.floorToDouble()) return uno.toInt().toString();
  return uno.toStringAsFixed(1).replaceAll('.', ',');
}
