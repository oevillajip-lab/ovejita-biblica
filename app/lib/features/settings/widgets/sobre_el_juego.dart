import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../../core/errores/errores.dart';
import '../../../core/resources/recursos.dart';
import '../../../core/theme/app_colors.dart';
import '../../guia/guia_completa_screen.dart';
import '../../info/info_screen.dart';
import '../reportar_ventana.dart';
import '../../../core/interfaz/pantalla_servidor.dart';
import '../../../core/interfaz/interfaz.dart';
import '../../../core/ui/icono_juego.dart';

/// Un botón de «Sobre el juego» (contenido: assets/ajustes/ajustes.json).
class _Item {
  const _Item(this.titulo, this.subtitulo, this.icono, this.abre);

  final String titulo;
  final String? subtitulo;
  final String icono;
  final String abre;

  static _Item? desdeJson(Map<String, dynamic> j) {
    final titulo = j['titulo'];
    final abre = j['abre'];
    if (titulo is! String || abre is! String || j['visible'] == false) {
      return null;
    }
    return _Item(titulo, j['subtitulo'] as String?, '${j['icono']}', abre);
  }
}

/// Lo mismo que trae el contenido, por si todavía no se pudo leer.
List<_Item> get _porDefecto => [
  _Item(
    Interfaz.t(
      'settings.sobre_el_juego.ver_guia_completa',
      'Ver guía completa',
    ),
    null,
    'guia',
    'guia',
  ),
  _Item(
    Interfaz.t(
      'settings.sobre_el_juego.volver_a_ver_las_ayudas',
      'Volver a ver las ayudas',
    ),
    Interfaz.t(
      'settings.sobre_el_juego.la_ventanita_de_cada_lugar_sale',
      'La ventanita de cada lugar sale otra vez la próxima vez que entres.',
    ),
    'ayudas',
    'ayudas',
  ),
  _Item(
    Interfaz.t('settings.sobre_el_juego.informacion', 'Información'),
    null,
    'info',
    'info',
  ),
  _Item(
    Interfaz.t('settings.sobre_el_juego.para_padres', 'Para padres'),
    null,
    'padres',
    'texto:padres',
  ),
  _Item(
    Interfaz.t(
      'settings.sobre_el_juego.politica_de_privacidad',
      'Política de privacidad',
    ),
    null,
    'privacidad',
    'texto:privacidad',
  ),
  _Item(
    Interfaz.t('settings.sobre_el_juego.terminos_de_uso', 'Términos de uso'),
    null,
    'terminos',
    'texto:terminos',
  ),
  _Item(
    Interfaz.t('settings.sobre_el_juego.creditos', 'Créditos'),
    null,
    'creditos',
    'texto:creditos',
  ),
  _Item(
    Interfaz.t('settings.sobre_el_juego.pagina_web', 'Página web'),
    null,
    'web',
    'web',
  ),
  _Item(
    Interfaz.t('settings.sobre_el_juego.contacto', 'Contacto'),
    null,
    'correo',
    'correo',
  ),
  _Item(
    Interfaz.t(
      'settings.sobre_el_juego.reportar_un_problema',
      'Reportar un problema',
    ),
    null,
    'problema',
    'problema',
  ),
  _Item(
    Interfaz.t(
      'settings.sobre_el_juego.calificar_el_juego',
      'Calificar el juego',
    ),
    Interfaz.t(
      'settings.sobre_el_juego.proximamente_en_la_play_store',
      'Próximamente en la Play Store',
    ),
    'estrella',
    'calificar',
  ),
];

const _iconos = <String, IconData>{
  'guia': Icons.menu_book_outlined,
  'ayudas': Icons.replay,
  'info': Icons.info_outline,
  'padres': Icons.family_restroom,
  'privacidad': Icons.privacy_tip_outlined,
  'terminos': Icons.gavel_outlined,
  'web': Icons.language,
  'correo': Icons.mail_outline,
  'problema': Icons.bug_report_outlined,
  'pregunta': Icons.help_outline,
  'iglesia': Icons.church_outlined,
  'enlace': Icons.open_in_new,
};

/// Sección «Sobre el juego» de Ajustes: títulos, orden y botones salen del
/// contenido, así se cambian sin compilar.
class SobreElJuego extends StatefulWidget {
  const SobreElJuego({
    super.key,
    required this.titulo,
    required this.onReiniciarAyudas,
  });

  /// Dibuja el título de la sección (el estilo lo pone Ajustes).
  final Widget Function(String texto) titulo;
  final VoidCallback onReiniciarAyudas;

  @override
  State<SobreElJuego> createState() => _SobreElJuegoState();
}

class _SobreElJuegoState extends State<SobreElJuego> {
  String _titulo = Interfaz.t(
    'settings.sobre_el_juego.sobre_el_juego',
    'Sobre el juego',
  );
  List<_Item> _items = _porDefecto;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/ajustes/ajustes.json'),
      ) as Map;
      final s = Map<String, dynamic>.from(j['sobre_el_juego'] as Map);
      final items = [
        for (final i in (s['items'] as List?) ?? const [])
          if (i is Map) ?_Item.desdeJson(Map<String, dynamic>.from(i)),
      ];
      if (!mounted || items.isEmpty) return;
      setState(() {
        _titulo = (s['titulo'] as String?) ?? _titulo;
        _items = items;
      });
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'sobre_el_juego.cargar');
    }
  }

  void _abrir(_Item i) {
    final abre = i.abre;
    Widget? pantalla;
    switch (abre) {
      case 'guia':
        pantalla = const GuiaCompletaScreen();
      case 'ayudas':
        widget.onReiniciarAyudas();
      case 'info':
        pantalla = const InfoScreen();
      case 'web':
        unawaited(abrirWeb(context));
      case 'correo':
        unawaited(escribirCorreo(context));
      case 'problema':
        unawaited(reportarProblema(context));
      case 'calificar':
        unawaited(calificarJuego(context));
      case final String t when t.startsWith('texto:'):
        pantalla = TextoScreen(seccion: t.substring(6), titulo: i.titulo);
      case final String t when t.startsWith('enlace:'):
        unawaited(abrirEnlace(context, t.substring(7)));
    }
    final p = pantalla;
    if (p != null) {
      unawaited(
        Navigator.of(context).push(RutaServidor<void>(builder: (_) => p)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      widget.titulo(_titulo),
      for (final i in _items)
        ListTile(
          leading: switch (i.icono) {
            'creditos' => const IconoJuego(IconoJuego.corazon, size: 28),
            'estrella' => const IconoJuego(IconoJuego.estrella, size: 28),
            _ => Icon(
              _iconos[i.icono] ?? Icons.chevron_right,
              color: AppColors.gold,
            ),
          },
          title: Text(i.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: i.subtitulo == null ? null : Text(i.subtitulo!),
          trailing: i.abre == 'web' || i.abre.startsWith('enlace:')
              ? const Icon(Icons.open_in_new, size: 18)
              : null,
          onTap: () => _abrir(i),
        ),
    ],
  );
}
