import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/config/app_info.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/resources/recursos.dart';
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

/// Textos de Información (contenido/recursos/assets/info/info.json: se
/// cambian sin compilar).
Future<Map<String, dynamic>?> _cargarInfo() async {
  try {
    final t = await Recursos.instance.texto('assets/info/info.json');
    return Map<String, dynamic>.from(jsonDecode(t) as Map);
  } catch (_) {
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
                    return const SinCopiaAviso(
                      texto:
                          'Esta información se descarga la primera vez que '
                          'entras con conexión.',
                    );
                  }
                  return ListView(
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

/// Acerca del juego: qué es, para quién, la dedicatoria, contacto y versión.
class InfoScreen extends StatelessWidget {
  const InfoScreen({super.key});

  @override
  Widget build(BuildContext context) => _ConInfo(
    titulo: 'Información',
    armar: (context, info) {
      final e = EstiloDesafio.de(context);
      final dedicatoria = Map<String, dynamic>.from(
        info['dedicatoria'] as Map? ?? const {},
      );
      final contacto = [
        for (final c in (info['contacto'] as List? ?? const []))
          Map<String, dynamic>.from(c as Map),
      ];
      final characterId = AppScope.of(context).mascot?.characterId ?? 'ovejita';
      return [
        Center(
          child: MascotAvatar(
            characterId: characterId,
            mood: MascotMood.happy,
            size: 150,
          ),
        ),
        SceneText('${info['nombre'] ?? AppInfo.name}', fontSize: 26),
        const SizedBox(height: 8),
        SceneText(
          '${info['descripcion'] ?? ''}',
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        const SizedBox(height: 6),
        SceneText(
          '${info['edades'] ?? ''}',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: e.tarjeta(destacar: true),
          child: Column(
            children: [
              Text(
                '${dedicatoria['titulo'] ?? ''}',
                textAlign: TextAlign.center,
                style: e.nombre,
              ),
              const SizedBox(height: 6),
              Text(
                '${dedicatoria['texto'] ?? ''}',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.35, color: e.texto),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final c in contacto) ...[
          _Correo(nombre: '${c['nombre']}', correo: '${c['correo']}'),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 6),
        Center(
          child: FutureBuilder<String>(
            future: UpdateService.installedVersion(),
            builder: (context, snap) =>
                Text('Versión ${snap.data ?? AppInfo.version}', style: e.suave),
          ),
        ),
      ];
    },
  );
}

/// Un correo con botón para copiarlo.
class _Correo extends StatelessWidget {
  const _Correo({required this.nombre, required this.correo});

  final String nombre;
  final String correo;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: e.tarjeta(),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(nombre, maxLines: 1, style: e.suave),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(correo, maxLines: 1, style: e.nombre),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 100,
            child: AppButton(
              label: 'Copiar',
              color: PlayfulColors.blue,
              compact: true,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: correo));
                if (context.mounted) {
                  showGameToast(context, 'Correo copiado: $correo');
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Privacidad, términos, padres o créditos: título y párrafos cortos.
class TextoScreen extends StatelessWidget {
  const TextoScreen({super.key, required this.seccion, required this.titulo});

  /// privacidad, terminos, padres o creditos.
  final String seccion;
  final String titulo;

  @override
  Widget build(BuildContext context) => _ConInfo(
    titulo: titulo,
    armar: (context, info) {
      final e = EstiloDesafio.de(context);
      final s = Map<String, dynamic>.from(
        ((info['secciones'] as Map?)?[seccion] as Map?) ?? const {},
      );
      return [
        for (final p in (s['parrafos'] as List? ?? const []))
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              '$p',
              style: TextStyle(fontSize: 16, height: 1.4, color: e.texto),
            ),
          ),
      ];
    },
  );
}

/// Guía del juego: cada cosa con su dibujo y una explicación corta (para
/// niños o para mayores, según el modo).
class GuiaScreen extends StatelessWidget {
  const GuiaScreen({super.key});

  @override
  Widget build(BuildContext context) => _ConInfo(
    titulo: 'Guía del juego',
    armar: (context, info) {
      final e = EstiloDesafio.de(context);
      final ninos = AppStyleData.of(context).isPlayful;
      final characterId = AppScope.of(context).mascot?.characterId ?? 'ovejita';
      Widget dibujo(String icono) => switch (icono) {
        'ovejita' => MascotAvatar(
          characterId: characterId,
          mood: MascotMood.happy,
          size: 60,
        ),
        'espiga' => const EspigaIcon(size: 48),
        'talento' => const TalentoIcon(size: 48),
        'pasos' => const PasosIcon(size: 44),
        'lampara' => const LamparaIcon(size: 52),
        _ => GameImage(icono),
      };
      return [
        for (final g in (info['guia'] as List? ?? const []))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
              decoration: e.tarjeta(),
              child: Row(
                children: [
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: Center(child: dibujo('${(g as Map)['icono']}')),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${g['titulo']}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: e.nombre,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${ninos ? g['ninos'] : g['mayores']}',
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
          ),
      ];
    },
  );
}

/// Reportar un problema: copia el correo y la versión para pegarlos en un
/// mail.
Future<void> reportarProblema(BuildContext context) async {
  final info = await _cargarInfo();
  final version = await UpdateService.installedVersion();
  final correo =
      (info?['correo_problemas'] as String?) ?? 'ovejitabiblica@gmail.com';
  await Clipboard.setData(
    ClipboardData(text: '$correo\nOvi versión $version\nProblema: '),
  );
  if (!context.mounted) return;
  unawaited(
    showGameDialog(
      context,
      title: 'Reportar un problema',
      message:
          'Copiamos el correo y la versión del juego. Escríbenos a $correo '
          'contando qué pasó (si puedes, con una captura). ¡Gracias por '
          'ayudarnos a mejorar!',
    ),
  );
}

/// Calificar el juego: llega cuando esté en la Play Store.
Future<void> calificarJuego(BuildContext context) => showGameDialog(
  context,
  title: 'Próximamente',
  message:
      'Muy pronto Ovi va a estar en la Play Store y vas a poder calificarlo '
      'desde aquí. ¡Gracias por jugar!',
);
