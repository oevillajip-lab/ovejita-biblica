import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../sound/voz.dart';
import '../theme/app_style.dart';

/// Botón 🔊: la ovejita lee [texto] en voz alta.
class BotonLeer extends StatelessWidget {
  const BotonLeer({super.key, required this.texto, this.tamano = 26});

  final String texto;
  final double tamano;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Leer en voz alta',
    onPressed: () => unawaited(Voz.instancia.leer(texto)),
    icon: Icon(
      Icons.volume_up_rounded,
      size: tamano,
      color: PlayfulColors.blue,
    ),
  );
}
