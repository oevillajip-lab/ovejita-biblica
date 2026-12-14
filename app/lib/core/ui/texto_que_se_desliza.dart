import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Un texto largo dentro de su propio espacio: si entra, se ve entero; si no,
/// queda en un cuadro de altura máxima, espera un momento para leer el
/// principio y después baja solo hasta el final. Así ninguna pregunta,
/// versículo o respuesta queda cortada ni empuja el resto de la pantalla.
/// Con el dedo también se puede deslizar (y ahí deja de bajar solo).
class TextoQueSeDesliza extends StatefulWidget {
  const TextoQueSeDesliza(
    this.texto, {
    super.key,
    required this.estilo,
    required this.alturaMaxima,
    this.alinear = TextAlign.start,
    this.pausa = const Duration(milliseconds: 1800),
  });

  final String texto;
  final TextStyle estilo;

  /// Alto del cuadro cuando el texto no entra.
  final double alturaMaxima;
  final TextAlign alinear;

  /// Cuánto se espera antes de empezar a bajar.
  final Duration pausa;

  @override
  State<TextoQueSeDesliza> createState() => _TextoQueSeDeslizaState();
}

class _TextoQueSeDeslizaState extends State<TextoQueSeDesliza> {
  final _control = ScrollController();
  Timer? _espera;
  bool _programado = false;
  bool _conElDedo = false;

  /// Espacio a la derecha para la barrita.
  static const _barra = 10.0;

  @override
  void didUpdateWidget(TextoQueSeDesliza anterior) {
    super.didUpdateWidget(anterior);
    if (anterior.texto != widget.texto) {
      _espera?.cancel();
      _programado = false;
      _conElDedo = false;
      if (_control.hasClients) _control.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _espera?.cancel();
    _control.dispose();
    super.dispose();
  }

  void _programar() {
    if (_programado || _conElDedo) return;
    _programado = true;
    _espera = Timer(widget.pausa, _bajar);
  }

  void _bajar() {
    if (!mounted || _conElDedo || !_control.hasClients) return;
    final falta = _control.position.maxScrollExtent - _control.offset;
    if (falta <= 0) return;
    // Despacio: unos 22 píxeles por segundo.
    _control.animateTo(
      _control.position.maxScrollExtent,
      duration: Duration(milliseconds: (falta * 45).round()),
      curve: Curves.linear,
    );
  }

  bool _alToque(ScrollStartNotification n) {
    if (n.dragDetails != null) {
      _conElDedo = true;
      _espera?.cancel();
      if (_control.hasClients) _control.jumpTo(_control.offset);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final texto = Text(
      widget.texto,
      style: widget.estilo,
      textAlign: widget.alinear,
    );
    return LayoutBuilder(
      builder: (context, box) {
        final medida = TextPainter(
          text: TextSpan(text: widget.texto, style: widget.estilo),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          textAlign: widget.alinear,
        )..layout(maxWidth: box.maxWidth);
        final alto = medida.height;
        medida.dispose();
        if (alto <= widget.alturaMaxima) return texto;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _programar();
        });
        return SizedBox(
          height: widget.alturaMaxima,
          child: NotificationListener<ScrollStartNotification>(
            onNotification: _alToque,
            child: Scrollbar(
              controller: _control,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _control,
                child: Padding(
                  padding: const EdgeInsets.only(right: _barra),
                  child: texto,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
