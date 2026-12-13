import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/errores/errores.dart';
import 'core/settings/app_preferences.dart';
import 'core/theme/temas.dart';
import 'core/sound/voz.dart';

/// La app se muestra enseguida (portada animada) y se conecta con el
/// servidor por detrás, así nunca queda una pantalla negra al abrir.
/// Las preferencias del teléfono se leen antes (es instantáneo) para que la
/// portada salga directo con el estilo de la edad del jugador.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // La app se ve siempre parada; solo los juegos acostados giran la pantalla
  // (PantallaHorizontal) y al salir vuelve sola a vertical.
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
  // Todo error que no sea "sin conexión" se registra en el servidor.
  Errores.instalar();
  final preferences = await AppPreferences.load();
  // El tema elegido (o el de niños) antes de dibujar la primera pantalla.
  await Temas.instancia.iniciar();
  await Voz.instancia.iniciar();
  runApp(OviApp(preferences: preferences));
}
