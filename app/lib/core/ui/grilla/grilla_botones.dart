import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_style.dart';
import '../diseno.dart';
import '../game_image.dart';
import 'pantallas_config.dart';

/// Un botón de una grilla: su id (para el contenido), título, ícono y qué
/// hace. [aviso] pone un numerito (mensajes, invitaciones…).
class BotonGrilla {
  const BotonGrilla({
    required this.id,
    required this.titulo,
    required this.icono,
    required this.onTap,
    this.aviso = 0,
    this.color,
  });

  final String id;
  final String titulo;
  final IconData icono;
  final VoidCallback? onTap;
  final int aviso;
  final Color? color;
}

/// Grilla de botones que ocupa todo el espacio que le dan, sin scroll: de 3
/// columnas (o de 2 si algún título no entra). Títulos, íconos, orden y qué
/// botones se ven salen del contenido ([pantalla] en pantallas.json). Todos
/// los títulos usan el mismo tamaño de letra.
class GrillaBotones extends StatefulWidget {
  const GrillaBotones({
    super.key,
    required this.pantalla,
    required this.botones,
  });

  final String pantalla;
  final List<BotonGrilla> botones;

  @override
  State<GrillaBotones> createState() => _GrillaBotonesState();
}

class _GrillaBotonesState extends State<GrillaBotones> {
  Map<String, BotonConfig> _config = const {};
  int _columnas = 3;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final c = await PantallasConfig.botones(widget.pantalla);
    final n = await PantallasConfig.columnas(widget.pantalla);
    if (!mounted) return;
    setState(() {
      _config = c;
      _columnas = n.clamp(2, 4);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ninos = AppStyleData.of(context).isPlayful;
    final lista =
        [
          for (final (i, b) in widget.botones.indexed)
            if (_config[b.id]?.visible ?? true) (i, b),
        ]..sort((a, b) {
          final oa = _config[a.$2.id]?.orden ?? a.$1;
          final ob = _config[b.$2.id]?.orden ?? b.$1;
          return oa.compareTo(ob);
        });
    if (lista.isEmpty) return const SizedBox.shrink();
    final titulos = [
      for (final (_, b) in lista) _config[b.id]?.titulo ?? b.titulo,
    ];
    const espacio = 10.0;
    final estilo = TextStyle(
      fontSize: ninos ? 16 : 14,
      fontWeight: FontWeight.w800,
      color: ninos ? PlayfulColors.outline : AppColors.textPrimary,
    );
    return LayoutBuilder(
      builder: (context, box) {
        var columnas = _columnas;
        double tamano(int c) => Diseno.tamanoParaTodos(
          textos: titulos,
          estilo: estilo,
          ancho: (box.maxWidth - espacio * (c - 1)) / c - 16,
          escala: MediaQuery.textScalerOf(context),
        );
        var letra = tamano(columnas);
        // Si con 3 columnas la letra queda muy chica, pasa a 2.
        if (columnas > 2 && letra < 12) {
          columnas = 2;
          letra = tamano(2);
        }
        final filas = (lista.length / columnas).ceil();
        final ancho = (box.maxWidth - espacio * (columnas - 1)) / columnas;
        final alto = box.hasBoundedHeight
            ? ((box.maxHeight - espacio * (filas - 1)) / filas).clamp(
                76.0,
                150.0,
              )
            : ancho * 0.75;
        return TamanoComun(
          tamano: letra,
          child: Wrap(
            spacing: espacio,
            runSpacing: espacio,
            children: [
              for (final (i, (_, b)) in lista.indexed)
                SizedBox(
                  width: ancho,
                  height: alto,
                  child: _Boton(
                    boton: b,
                    titulo: titulos[i],
                    icono: _config[b.id]?.icono,
                    estilo: estilo,
                    ninos: ninos,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Boton extends StatelessWidget {
  const _Boton({
    required this.boton,
    required this.titulo,
    required this.icono,
    required this.estilo,
    required this.ninos,
  });

  final BotonGrilla boton;
  final String titulo;
  final String? icono;
  final TextStyle estilo;
  final bool ninos;

  @override
  Widget build(BuildContext context) {
    final color =
        boton.color ?? (ninos ? PlayfulColors.orange : AppColors.gold);
    final imagen = icono;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(ninos ? 18 : 14),
        side: BorderSide(
          color: ninos ? PlayfulColors.outline : AppColors.goldSoft,
          width: ninos ? 2.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(ninos ? 18 : 14),
        onTap: boton.onTap,
        child: Opacity(
          opacity: boton.onTap == null ? 0.45 : 1,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Expanded(
                      child: FittedBox(
                        child: imagen != null
                            ? SizedBox(
                                width: 48,
                                height: 48,
                                child: GameImage(imagen),
                              )
                            : Icon(boton.icono, color: color, size: 48),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextoUnaLinea(titulo, estilo: estilo),
                  ],
                ),
              ),
              if (boton.aviso > 0)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: PlayfulColors.red,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      boton.aviso > 99 ? '99+' : '${boton.aviso}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
