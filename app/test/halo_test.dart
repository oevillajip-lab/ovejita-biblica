import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/theme/app_style.dart';
import 'package:ovejita_biblica/core/ui/app_background.dart';

/// De noche, la letra que va sobre el cielo lleva borde claro aunque tenga
/// un color oscuro puesto a mano; la que va dentro de una tarjeta de
/// Material, no. De día, sin borde. Cada pantalla puede sacarlo.
void main() {
  Future<TextStyle> estiloDe(
    WidgetTester t,
    DayPhase fase, {
    bool enTarjeta = false,
    bool? forzado,
  }) async {
    const texto = Text(
      'Puntos',
      style: TextStyle(color: Color(0xFF3E2723), fontSize: 20),
    );
    final hijo = Center(child: enTarjeta ? const Card(child: texto) : texto);
    final fondo = AppBackground(phase: fase, child: hijo);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: const [AppStyleData(AppStyle.playful)]),
        home: Scaffold(
          body: forzado == null ? fondo : Halo(forzado: forzado, child: fondo),
        ),
      ),
    );
    final rich = t.widget<RichText>(
      find.descendant(of: find.byType(Text), matching: find.byType(RichText)),
    );
    return rich.text.style!;
  }

  testWidgets('de noche, la letra oscura sobre el cielo lleva borde', (
    t,
  ) async {
    final s = await estiloDe(t, DayPhase.night);
    expect(s.color, const Color(0xFF3E2723));
    expect(s.shadows, isNotEmpty);
  });

  testWidgets('dentro de una tarjeta no lleva borde', (t) async {
    final s = await estiloDe(t, DayPhase.night, enTarjeta: true);
    expect(s.shadows, anyOf(isNull, isEmpty));
  });

  testWidgets('de día no lleva borde', (t) async {
    final s = await estiloDe(t, DayPhase.day);
    expect(s.shadows, anyOf(isNull, isEmpty));
  });

  testWidgets('la pantalla puede sacarlo desde el servidor', (t) async {
    final s = await estiloDe(t, DayPhase.night, forzado: false);
    expect(s.shadows, anyOf(isNull, isEmpty));
  });
}
