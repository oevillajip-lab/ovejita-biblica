import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/errores/errores.dart';
import '../../core/resources/recursos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Donaciones y pagos: todo viene del servidor
/// (contenido/recursos/assets/donaciones/donaciones.json), así se cambian
/// los datos, se suman métodos o se apaga sin compilar.
class Donaciones {
  Donaciones({
    this.activo = false,
    String? boton,
    this.titulo = '',
    this.texto = '',
    this.metodos = const [],
  }) : boton =
           boton ??
           Interfaz.t(
             'donaciones.donaciones_screen.apoyar_a_ovi',
             'Apoyar a Ovi',
           );

  final bool activo;
  final String boton;
  final String titulo;
  final String texto;
  final List<MetodoDonacion> metodos;

  static const _clave = 'assets/donaciones/donaciones.json';
  static Donaciones? _ultima;

  /// Lo último leído (para mostrar sin esperar).
  static Donaciones get ultima => _ultima ?? Donaciones();

  static Future<Donaciones> cargar() async {
    try {
      final j = jsonDecode(await Recursos.instance.texto(_clave));
      if (j is Map) {
        _ultima = Donaciones(
          activo: j['activo'] == true,
          boton:
              (j['boton'] as String?) ??
              Interfaz.t(
                'donaciones.donaciones_screen.apoyar_a_ovi_2',
                'Apoyar a Ovi',
              ),
          titulo: (j['titulo'] as String?) ?? '',
          texto: (j['texto'] as String?) ?? '',
          metodos: [
            for (final m in (j['metodos'] as List?) ?? const [])
              if (m is Map)
                MetodoDonacion.desdeJson(Map<String, dynamic>.from(m)),
          ],
        );
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'donaciones.cargar');
    }
    return ultima;
  }
}

class MetodoDonacion {
  const MetodoDonacion({
    required this.nombre,
    this.detalle = '',
    this.copiar,
    this.enlace,
    this.imagen,
  });

  final String nombre;
  final String detalle;

  /// Dato que se copia con un toque (cuenta, alias, número).
  final String? copiar;

  /// Dirección que se abre (página de pago).
  final String? enlace;

  /// QR u otra imagen (clave de recursos).
  final String? imagen;

  static String? _texto(Object? v) =>
      v is String && v.trim().isNotEmpty ? v.trim() : null;

  factory MetodoDonacion.desdeJson(Map<String, dynamic> j) => MetodoDonacion(
    nombre: (j['nombre'] as String?) ?? '',
    detalle: (j['detalle'] as String?) ?? '',
    copiar: _texto(j['copiar']),
    enlace: _texto(j['enlace']),
    imagen: _texto(j['imagen']),
  );
}

class DonacionesScreen extends StatefulWidget {
  const DonacionesScreen({super.key});

  @override
  State<DonacionesScreen> createState() => _DonacionesScreenState();
}

class _DonacionesScreenState extends State<DonacionesScreen> {
  late Future<Donaciones> _datos = Donaciones.cargar();

  Future<void> _abrir(String enlace) async {
    var abrio = false;
    try {
      final uri = Uri.tryParse(enlace);
      if (uri != null) {
        abrio = await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'donaciones.abrir');
    }
    if (!abrio && mounted) {
      showGameToast(
        context,
        Interfaz.t(
          'donaciones.donaciones_screen.no_se_pudo_abrir_prueba_de_n',
          'No se pudo abrir. Prueba de nuevo más tarde.',
        ),
      );
    }
  }

  Future<void> _copiar(String dato) async {
    await Clipboard.setData(ClipboardData(text: dato));
    if (mounted) {
      showGameToast(
        context,
        Interfaz.t('donaciones.donaciones_screen.copiado', '¡Copiado!'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: FutureBuilder<Donaciones>(
            future: _datos,
            initialData: Donaciones._ultima,
            builder: (context, snap) {
              final d = snap.data;
              return Column(
                children: [
                  GameTopBar(
                    title:
                        d?.boton ??
                        Interfaz.t(
                          'donaciones.donaciones_screen.apoyar_a_ovi_3',
                          'Apoyar a Ovi',
                        ),
                  ),
                  Expanded(
                    child: d == null
                        ? const Center(child: CircularProgressIndicator())
                        : RefreshIndicator(
                            onRefresh: () async {
                              final nuevo = Donaciones.cargar();
                              setState(() => _datos = nuevo);
                              await nuevo;
                            },
                            child: ListView(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                              children: [
                                if (d.titulo.isNotEmpty)
                                  Text(
                                    d.titulo,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800,
                                      color: TextoFondo.fuerte(context),
                                    ),
                                  ),
                                if (d.texto.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      4,
                                      8,
                                      4,
                                      16,
                                    ),
                                    child: Text(
                                      d.texto,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 16,
                                        color: TextoFondo.fuerte(context),
                                      ),
                                    ),
                                  ),
                                if (!d.activo || d.metodos.isEmpty)
                                  Text(
                                    Interfaz.t(
                                      'donaciones.donaciones_screen.por_ahora_no_hay_formas_de',
                                      'Por ahora no hay formas de apoyo disponibles.',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: TextoFondo.suave(context),
                                    ),
                                  )
                                else
                                  for (final m in d.metodos) _metodo(m),
                              ],
                            ),
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _metodo(MetodoDonacion m) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.goldSoft, width: 1.5),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          m.nombre,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
        if (m.detalle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(m.detalle, style: TextStyle(color: AppColors.textSecondary)),
        ],
        if (m.imagen case final img?) ...[
          const SizedBox(height: 10),
          SizedBox(height: 200, child: GameImage(img)),
        ],
        if (m.copiar case final dato?) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => unawaited(_copiar(dato)),
            icon: const Icon(Icons.copy_rounded),
            label: Text(dato),
          ),
        ],
        if (m.enlace case final enlace?) ...[
          const SizedBox(height: 8),
          BotonServidor(
            id: 'donaciones.donaciones_screen.ir_a_pagar',
            child: FilledButton.icon(
              onPressed: () => unawaited(_abrir(enlace)),
              icon: const Icon(Icons.open_in_new_rounded),
              label: Text(
                Interfaz.t(
                  'donaciones.donaciones_screen.ir_a_pagar_2',
                  'Ir a pagar',
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
