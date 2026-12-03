import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ovejita_biblica/core/theme/app_colors.dart';
import 'package:ovejita_biblica/core/theme/app_style.dart';
import 'package:ovejita_biblica/core/theme/temas.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'temas.json del contenido: todos completos y el de niños primero',
    () async {
      await Temas.instancia.cargar();
      final lista = Temas.instancia.lista;
      expect(lista.length, Temas.deLaApp.length);
      expect(lista.first.id, Temas.predefinido);
      expect(lista.first.estilo, AppStyle.playful);
      expect(
        {for (final t in lista) t.id}.length,
        lista.length,
        reason: 'ids repetidos',
      );
      // Lo que trae la app es igual a lo del servidor (por si no hay conexión).
      for (final (i, t) in lista.indexed) {
        final app = Temas.deLaApp[i];
        expect(t.id, app.id);
        expect(t.nombre, app.nombre);
        expect(t.estilo, app.estilo);
        expect(t.fondo, app.fondo, reason: t.id);
        expect(t.detalle, app.detalle, reason: t.id);
        expect(t.borde, app.borde, reason: t.id);
        expect(t.texto, app.texto, reason: t.id);
      }
    },
  );

  test('elegir un tema cambia la paleta de toda la app', () async {
    await Temas.instancia.elegir('cielo');
    expect(AppColors.background, const Color(0xFFE3F2FB));
    expect(AppColors.gold, const Color(0xFF1F3A68));
    await Temas.instancia.elegir('ninos');
    expect(Temas.instancia.actual.colorido, isTrue);
    expect(AppColors.background, const Color(0xFFFFFFFF));
  });

  test('un tema sin id o nombre se ignora', () {
    expect(Tema.desdeJson({'nombre': 'X'}), isNull);
    expect(Tema.desdeJson({'id': 'x'}), isNull);
  });
}
