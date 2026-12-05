import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_style.dart';
import '../../../core/ui/app_button.dart';
import '../../../core/ui/game_dialog.dart';
import '../../../core/ui/game_image.dart';
import 'estilo_biblia.dart';
import 'estudio_biblia.dart';
import 'marca.dart';
import 'versiculo_vista.dart';
import '../compartir/compartir_versiculo.dart';
import '../../../core/interfaz/interfaz.dart';
import '../../../core/interfaz/boton_servidor.dart';

/// Menú al tocar un versículo (o el capítulo): color, favorito, nota y
/// copiar. Lo que se elige se guarda enseguida.
Future<void> mostrarMenuMarca(
  BuildContext context, {
  required String libro,
  required String nombreLibro,
  required int capitulo,
  required int versiculo,
  String? texto,
  String version = '',
}) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: Colors.white,
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => _MenuMarca(
    libro: libro,
    nombreLibro: nombreLibro,
    capitulo: capitulo,
    versiculo: versiculo,
    texto: texto,
    version: version,
  ),
);

class _MenuMarca extends StatelessWidget {
  const _MenuMarca({
    required this.libro,
    required this.nombreLibro,
    required this.capitulo,
    required this.versiculo,
    required this.texto,
    required this.version,
  });

  final String version;
  final String libro;
  final String nombreLibro;
  final int capitulo;
  final int versiculo;
  final String? texto;

  String get _referencia => versiculo == 0
      ? Interfaz.f('estudio.menu_marca.capitulo', '{1} {2} (capítulo)', [
          nombreLibro,
          capitulo,
        ])
      : '$nombreLibro $capitulo:$versiculo';

  MarcaBiblia _actual(EstudioBiblia estudio) =>
      estudio.marca(libro, capitulo, versiculo) ??
      MarcaBiblia(
        libro: libro,
        capitulo: capitulo,
        versiculo: versiculo,
        actualizada: DateTime.now(),
      );

  Future<void> _nota(BuildContext context, MarcaBiblia m) async {
    final nueva = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _HojaNota(titulo: _referencia, inicial: m.nota),
    );
    if (nueva == null) return;
    await EstudioBiblia.instancia.guardar(m.con(nota: nueva));
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloBiblia.de(context);
    final estudio = EstudioBiblia.instancia;
    return SafeArea(
      child: ListenableBuilder(
        listenable: estudio,
        builder: (context, _) {
          final m = _actual(estudio);
          final t = texto;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(_referencia, style: e.titulo),
                if (t != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    t,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.4,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  Interfaz.t('estudio.menu_marca.marcador', 'Marcador'),
                  style: e.suave,
                ),
                const SizedBox(height: 8),
                _Colores(
                  elegido: m.color,
                  e: e,
                  onElegir: (id) =>
                      unawaited(estudio.guardar(m.con(color: () => id))),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _Opcion(
                        imagen: imagenFavorito,
                        texto: m.favorito
                            ? Interfaz.t(
                                'estudio.menu_marca.favorito',
                                'Favorito',
                              )
                            : Interfaz.t(
                                'estudio.menu_marca.a_favoritos',
                                'A favoritos',
                              ),
                        activo: m.favorito,
                        e: e,
                        onTap: () => unawaited(
                          estudio.guardar(m.con(favorito: !m.favorito)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _Opcion(
                        imagen: imagenNota,
                        texto: m.nota.isEmpty
                            ? Interfaz.t('estudio.menu_marca.nota', 'Nota')
                            : Interfaz.t(
                                'estudio.menu_marca.ver_nota',
                                'Ver nota',
                              ),
                        activo: m.nota.isNotEmpty,
                        e: e,
                        onTap: () => _nota(context, m),
                      ),
                    ),
                  ],
                ),
                if (versiculo > 0 && texto != null) ...[
                  const SizedBox(height: 10),
                  _Opcion(
                    imagen: imagenFavorito,
                    texto: Interfaz.t(
                      'estudio.menu_marca.compartir',
                      'Compartir',
                    ),
                    activo: false,
                    e: e,
                    onTap: () {
                      Navigator.of(context).pop();
                      unawaited(
                        compartirVersiculo(
                          context,
                          libro: libro,
                          nombreLibro: nombreLibro,
                          capitulo: capitulo,
                          versiculo: versiculo,
                          texto: texto!,
                          version: version,
                        ),
                      );
                    },
                  ),
                ],
                if (m.nota.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    m.nota,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (t != null) ...[
                  const SizedBox(height: 16),
                  AppButton(
                    id: 'estudio.menu_marca.copiar_versiculo',
                    label: Interfaz.t(
                      'estudio.menu_marca.copiar_versiculo_2',
                      'Copiar versículo',
                    ),
                    color: PlayfulColors.blue,
                    compact: true,
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: '$t ($_referencia)'),
                      );
                      if (context.mounted) {
                        showGameToast(
                          context,
                          Interfaz.t(
                            'estudio.menu_marca.versiculo_copiado',
                            'Versículo copiado.',
                          ),
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Círculos de colores y «sin color».
class _Colores extends StatelessWidget {
  const _Colores({
    required this.elegido,
    required this.e,
    required this.onElegir,
  });

  final String? elegido;
  final EstiloBiblia e;
  final ValueChanged<String?> onElegir;

  @override
  Widget build(BuildContext context) {
    Widget circulo({
      required Color color,
      required bool marcado,
      required String nombre,
      required VoidCallback onTap,
      bool vacio = false,
    }) => Semantics(
      button: true,
      selected: marcado,
      label: nombre,
      child: BotonServidor(
        id: 'estudio.menu_marca.toque_toque',
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: vacio ? Colors.white : color,
              shape: BoxShape.circle,
              border: Border.all(
                color: marcado ? e.texto : e.borde,
                width: marcado ? 3.5 : e.anchoBorde,
              ),
            ),
            child: vacio ? CustomPaint(painter: _Tachado(e.borde)) : null,
          ),
        ),
      ),
    );
    return Wrap(
      spacing: 12,
      runSpacing: 10,
      children: [
        for (final c in ColorMarcador.todos)
          circulo(
            color: c.punto,
            marcado: c.id == elegido,
            nombre: c.nombre,
            onTap: () => onElegir(c.id),
          ),
        circulo(
          color: Colors.white,
          marcado: elegido == null,
          nombre: Interfaz.t('estudio.menu_marca.sin_color', 'Sin color'),
          vacio: true,
          onTap: () => onElegir(null),
        ),
      ],
    );
  }
}

/// Raya en diagonal: «sin color».
class _Tachado extends CustomPainter {
  const _Tachado(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(size.width * 0.25, size.height * 0.75),
      Offset(size.width * 0.75, size.height * 0.25),
      p,
    );
  }

  @override
  bool shouldRepaint(_Tachado old) => old.color != color;
}

/// Botón con dibujo del juego (estrella o carta) y texto en una línea.
class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.imagen,
    required this.texto,
    required this.activo,
    required this.e,
    required this.onTap,
  });

  final String imagen;
  final String texto;
  final bool activo;
  final EstiloBiblia e;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: activo ? Color.lerp(e.acento, Colors.white, 0.8) : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(e.ninos ? 18 : 14),
      side: BorderSide(color: activo ? e.acento : e.borde, width: e.anchoBorde),
    ),
    child: BotonServidor(
      id: 'estudio.menu_marca.toque_toque_2',
      child: InkWell(
        borderRadius: BorderRadius.circular(e.ninos ? 18 : 14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Opacity(
                opacity: activo ? 1 : 0.45,
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: GameImage(imagen),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    texto,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: e.texto,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Escribir o cambiar la nota.
class _HojaNota extends StatefulWidget {
  const _HojaNota({required this.titulo, required this.inicial});

  final String titulo;
  final String inicial;

  @override
  State<_HojaNota> createState() => _HojaNotaState();
}

class _HojaNotaState extends State<_HojaNota> {
  late final _texto = TextEditingController(text: widget.inicial);

  @override
  void dispose() {
    _texto.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloBiblia.de(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        18,
        20,
        18 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            Interfaz.f('estudio.menu_marca.nota_2', 'Nota · {1}', [
              widget.titulo,
            ]),
            style: e.titulo,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _texto,
            autofocus: true,
            maxLength: 1000,
            minLines: 3,
            maxLines: 8,
            style: TextStyle(color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: Interfaz.t(
                'estudio.menu_marca.que_te_ensena_este_versiculo',
                '¿Qué te enseña este versículo?',
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: e.borde),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              if (widget.inicial.isNotEmpty) ...[
                Expanded(
                  child: AppButton(
                    id: 'estudio.menu_marca.borrar_nota',
                    label: Interfaz.t(
                      'estudio.menu_marca.borrar_nota_2',
                      'Borrar nota',
                    ),
                    color: PlayfulColors.red,
                    compact: true,
                    onPressed: () => Navigator.pop(context, ''),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: AppButton(
                  id: 'estudio.menu_marca.guardar',
                  label: Interfaz.t('estudio.menu_marca.guardar_2', 'Guardar'),
                  color: PlayfulColors.green,
                  compact: true,
                  onPressed: () => Navigator.pop(context, _texto.text.trim()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
