import 'package:material_ui/material_ui.dart';

/// Pantalla del juego de memoria. Por ahora es un esqueleto: muestra la
/// cantidad de parejas configurada desde el servidor.
class MemoriaScreen extends StatelessWidget {
  const MemoriaScreen({super.key, required this.pairs});

  final int pairs;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Memoria')),
      body: Center(
        child: Text(
          'Encuentra las $pairs parejas',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
    );
  }
}
