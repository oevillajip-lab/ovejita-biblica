import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/errores/errores.dart';
import 'core/settings/app_preferences.dart';

/// La app se muestra enseguida (portada animada) y se conecta con el
/// servidor por detrás, así nunca queda una pantalla negra al abrir.
/// Las preferencias del teléfono se leen antes (es instantáneo) para que la
/// portada salga directo con el estilo de la edad del jugador.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Todo error que no sea "sin conexión" se registra en el servidor.
  Errores.instalar();
  final preferences = await AppPreferences.load();
  runApp(OviApp(preferences: preferences));
}
