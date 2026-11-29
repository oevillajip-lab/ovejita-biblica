import 'package:material_ui/material_ui.dart';

import 'app.dart';

/// La app se muestra enseguida (portada animada) y se conecta con el
/// servidor por detrás, así nunca queda una pantalla negra al abrir.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const OviApp());
}
