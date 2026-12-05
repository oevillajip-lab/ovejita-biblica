import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_scope.dart';
import '../../core/config/app_info.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/resources/recursos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/economy_icons.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/scene_text.dart';
import '../../core/update/update_service.dart';
import '../desafio/insignia.dart';
import '../mascot/mascot_avatar.dart';
import '../../core/errores/errores.dart';
import '../mascot/lista_con_ovejita.dart';
import '../../core/interfaz/interfaz.dart';

/// Textos de Información (contenido/recursos/assets/info/info.json: se
/// cambian sin compilar).
Future<Map<String, dynamic>?> _cargarInfo() async {
  try {
    final t = await Recursos.instance.texto('assets/info/info.json');
    return Map<String, dynamic>.from(jsonDecode(t) as Map);
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'info_screen.cargarInfo');
    return null;
  }
}

/// Pantalla base: barra de arriba y el contenido cuando llegan los textos.
class _ConInfo extends StatefulWidget {
  const _ConInfo({required this.titulo, required this.armar});

  final String titulo;
  final List<Widget> Function(BuildContext, Map<String, dynamic>) armar;

  @override
  State<_ConInfo> createState() => _ConInfoState();
}

class _ConInfoState extends State<_ConInfo> {
  final _info = _cargarInfo();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AppBackground(
      showHills: false,
      child: SafeArea(
        child: Column(
          children: [
            GameTopBar(title: widget.titulo),
            Expanded(
              child: FutureBuilder<Map<String, dynamic>?>(
                future: _info,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final info = snap.data;
                  if (info == null) {
                    return SinCopiaAviso(
                      texto: Interfaz.t(
                        'info.info_screen.esta_informacion_se_descarga',
                        'Esta información se descarga la primera vez que entras con conexión.',
                      ),
                    );
                  }
                  return ListaConOvejita(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    children: widget.armar(context, info),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Dibujo de una fila (ovejita, íconos de la economía o una imagen).
Widget _dibujo(BuildContext context, String icono, double size) {
  final characterId = AppScope.of(context).mascot?.characterId ?? 'ovejita';
  return switch (icono) {
    'ovejita' => MascotAvatar(
      characterId: characterId,
      mood: MascotMood.happy,
      size: size,
    ),
    'espiga' => EspigaIcon(size: size * 0.8),
    'talento' => TalentoIcon(size: size * 0.8),
    'pasos' => PasosIcon(size: size * 0.75),
    'lampara' => LamparaIcon(size: size * 0.85),
    _ => GameImage(icono),
  };
}

/// Cabecera de cada pantalla: dibujo grande, título y una línea.
class _Cabecera extends StatelessWidget {
  const _Cabecera({required this.titulo, required this.intro, this.icono});

  final String titulo;
  final String intro;
  final String? icono;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final playful = AppStyleData.of(context).isPlayful;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
      decoration: e.tarjeta(destacar: true),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Center(child: _dibujo(context, icono ?? 'ovejita', 84)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SceneText(
                    playful ? titulo.toUpperCase() : titulo,
                    fontSize: playful ? 22 : 20,
                    textAlign: TextAlign.start,
                  ),
                ),
                if (intro.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    intro,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                      color: e.texto,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Una tarjeta con dibujo, título y texto corto.
class _Item extends StatelessWidget {
  const _Item({required this.icono, required this.titulo, required this.texto});

  final String icono;
  final String titulo;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: e.tarjeta(),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: Center(child: _dibujo(context, icono, 56)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: e.nombre,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    texto,
                    style: TextStyle(
                      fontSize: 14.5,
                      height: 1.3,
                      color: e.texto,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Acerca del juego: qué es, para quién, la firma del creador, contacto y
/// versión.
class InfoScreen extends StatelessWidget {
  const InfoScreen({super.key});

  @override
  Widget build(BuildContext context) => _ConInfo(
    titulo: Interfaz.t('info.info_screen.informacion', 'Información'),
    armar: (context, info) {
      final e = EstiloDesafio.de(context);
      return [
        _Cabecera(
          titulo: '${info['nombre'] ?? AppInfo.name}',
          intro: '${info['descripcion'] ?? ''}',
        ),
        const SizedBox(height: 10),
        _Item(
          icono: 'assets/ligas/corderitos.png',
          titulo: Interfaz.t(
            'info.info_screen.para_toda_la_familia',
            'Para toda la familia',
          ),
          texto: '${info['edades'] ?? ''}',
        ),
        const SizedBox(height: 6),
        // La firma del creador y su frase.
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
          decoration: e.tarjeta(destacar: true),
          child: Column(
            children: [
              Text(
                '${info['firma'] ?? ''}',
                textAlign: TextAlign.center,
                style: e.nombre,
              ),
              if ('${info['frase'] ?? ''}'.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  '«${info['frase']}»',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w300,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        // Contacto y página web: sin mostrar direcciones, se abren solas.
        Row(
          children: [
            Expanded(
              child: AppButton(
                id: 'info.info_screen.contacto',
                label: Interfaz.t('info.info_screen.contacto_2', 'Contacto'),
                color: PlayfulColors.blue,
                compact: true,
                onPressed: () => escribirCorreo(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                id: 'info.info_screen.pagina_web',
                label: Interfaz.t(
                  'info.info_screen.pagina_web_2',
                  'Página web',
                ),
                color: PlayfulColors.green,
                compact: true,
                onPressed: () => abrirWeb(context),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Center(
          child: FutureBuilder<String>(
            future: UpdateService.installedVersion(),
            builder: (context, snap) => Text(
              Interfaz.f('info.info_screen.version', 'Versión {1}', [
                snap.data ?? AppInfo.version,
              ]),
              style: e.suave.copyWith(color: TextoFondo.suave(context)),
            ),
          ),
        ),
      ];
    },
  );
}

/// Privacidad, términos, padres o créditos: cabecera y tarjetas con dibujo,
/// título y texto corto.
class TextoScreen extends StatelessWidget {
  const TextoScreen({super.key, required this.seccion, required this.titulo});

  /// privacidad, terminos, padres o creditos.
  final String seccion;
  final String titulo;

  @override
  Widget build(BuildContext context) => _ConInfo(
    titulo: titulo,
    armar: (context, info) {
      final s = Map<String, dynamic>.from(
        ((info['secciones'] as Map?)?[seccion] as Map?) ?? const {},
      );
      final items = [
        for (final i in (s['items'] as List? ?? const []))
          Map<String, dynamic>.from(i as Map),
      ];
      return [
        _Cabecera(
          titulo: '${s['titulo'] ?? titulo}',
          intro: '${s['intro'] ?? ''}',
          icono: items.isEmpty ? null : '${items.first['icono']}',
        ),
        const SizedBox(height: 12),
        for (final i in items)
          _Item(
            icono: '${i['icono']}',
            titulo: '${i['titulo']}',
            texto: '${i['texto']}',
          ),
      ];
    },
  );
}

/// Correo del juego (contenido: info.json).
String _correoDe(Map<String, dynamic>? info, String clave) {
  final directo = info?[clave];
  if (directo is String && directo.contains('@')) return directo;
  final lista = info?['contacto'];
  if (lista is List && lista.isNotEmpty && lista.first is Map) {
    final c = (lista.first as Map)['correo'];
    if (c is String && c.contains('@')) return c;
  }
  return 'oviaventurabiblica@gmail.com';
}

/// Abre la app de correo con la dirección del juego ya puesta. Si el
/// teléfono no tiene app de correo, la copia y lo avisa.
Future<void> escribirCorreo(
  BuildContext context, {
  String clave = 'correo_contacto',
  String? asunto,
  String cuerpo = '',
}) async {
  asunto ??= Interfaz.t(
    'info.info_screen.ovi_aventura_biblica',
    'Ovi: aventura bíblica',
  );
  final info = await _cargarInfo();
  final correo = _correoDe(info, clave);
  final consulta = [
    'subject=${Uri.encodeComponent(asunto)}',
    if (cuerpo.isNotEmpty) 'body=${Uri.encodeComponent(cuerpo)}',
  ].join('&');
  final uri = Uri.parse(
    Interfaz.f('info.info_screen.mailto', 'mailto:{1}?{2}', [correo, consulta]),
  );
  var abrio = false;
  try {
    abrio = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'info_screen.escribirCorreo');
    abrio = false;
  }
  if (abrio || !context.mounted) return;
  await Clipboard.setData(ClipboardData(text: correo));
  if (!context.mounted) return;
  unawaited(
    showGameDialog(
      context,
      title: Interfaz.t('info.info_screen.escribenos', 'Escríbenos'),
      message: Interfaz.f(
        'info.info_screen.direccion_para_que_la_pegues_donde',
        '{1}dirección para que la pegues donde quieras: {2}',
        [
          Interfaz.t(
            'info.info_screen.no_encontramos_una_app_de_co',
            'No encontramos una app de correo en este teléfono. Copiamos la ',
          ),
          correo,
        ],
      ),
    ),
  );
}

/// Abre la página web del juego (contenido: info.json) en el navegador.
Future<void> abrirWeb(BuildContext context) async {
  final info = await _cargarInfo();
  final web = info?['web'];
  if (!context.mounted) return;
  await abrirEnlace(
    context,
    web is String && web.startsWith('https://')
        ? web
        : 'https://oevillajip-lab.github.io/ovejita-actualizaciones/',
  );
}

/// Abre un enlace (solo https) en el navegador.
Future<void> abrirEnlace(BuildContext context, String url) async {
  var abrio = false;
  if (url.startsWith('https://')) {
    try {
      abrio = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'info_screen.abrirEnlace');
      abrio = false;
    }
  }
  if (!abrio && context.mounted) {
    showGameToast(
      context,
      Interfaz.t(
        'info.info_screen.no_se_pudo_abrir_la_pagina_p',
        'No se pudo abrir la página. Prueba más tarde.',
      ),
    );
  }
}

/// Reportar un problema: abre el correo con la versión del juego ya escrita.
Future<void> reportarProblema(BuildContext context) async {
  final version = await UpdateService.installedVersion();
  if (!context.mounted) return;
  await escribirCorreo(
    context,
    clave: 'correo_problemas',
    asunto: Interfaz.f(
      'info.info_screen.problema_en_ovi_version',
      'Problema en Ovi (versión {1})',
      [version],
    ),
    cuerpo: Interfaz.f(
      'info.info_screen.version_del_juego_n_ncuentanos_que',
      'Versión del juego: {1}\n\nCuéntanos qué pasó (si puedes, adjunta una captura):\n\n',
      [version],
    ),
  );
}

/// Calificar el juego: llega cuando esté en la Play Store.
Future<void> calificarJuego(BuildContext context) => showGameDialog(
  context,
  title: Interfaz.t('info.info_screen.proximamente', 'Próximamente'),
  message: Interfaz.t(
    'info.info_screen.muy_pronto_ovi_va_a_estar_en',
    'Muy pronto Ovi va a estar en la Play Store y vas a poder calificarlo desde aquí. ¡Gracias por jugar!',
  ),
);
