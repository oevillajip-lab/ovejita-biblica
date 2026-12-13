export 'pendientes.dart';

import '../../core/ui/globo_aviso.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import 'pendientes.dart';
import '../../core/push/push_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import '../desafio/insignia.dart';
import '../../core/errores/errores.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Dibujo del sobre (contenido/recursos/assets/iconos/sobre.png).
const sobreImagen = 'assets/iconos/sobre.png';

/// Numerito rojo de «sin leer» (o nada si es cero; «!» con
/// [GloboAviso.alerta]).
class Globo extends StatelessWidget {
  const Globo(this.cuenta, {super.key});

  final int cuenta;

  @override
  Widget build(BuildContext context) => GloboAviso(cuenta, alto: 22);
}

/// Botón redondo con el sobre y su numerito.
class SobreBoton extends StatelessWidget {
  const SobreBoton({
    super.key,
    required this.cuenta,
    required this.onTap,
    this.size = 52,
  });

  final int cuenta;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Semantics(
      button: true,
      label: cuenta > 0
          ? Interfaz.f(
              'rebano.mensajes.mensajes_nuevos',
              'Mensajes, {1} nuevos',
              [cuenta],
            )
          : Interfaz.t('rebano.mensajes.mensajes', 'Mensajes'),
      child: BotonServidor(
        id: 'rebano.mensajes.toque_toque',
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: size + 8,
            height: size + 8,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  top: 8,
                  child: Container(
                    width: size,
                    height: size,
                    padding: EdgeInsets.all(size * 0.14),
                    decoration: BoxDecoration(
                      color: playful ? PlayfulColors.yellow : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: playful ? PlayfulColors.outline : AppColors.gold,
                        width: playful ? 3 : 1.5,
                      ),
                    ),
                    child: const GameImage(sobreImagen),
                  ),
                ),
                Positioned(right: 0, top: 0, child: Globo(cuenta)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un mensaje recibido o mandado.
class Mensaje {
  Mensaje(Map<String, dynamic> j)
    : id = (j['id'] as num).toInt(),
      de = j['de'] as String?,
      deNombre =
          (j['de_nombre'] as String?) ??
          Interfaz.t('rebano.mensajes.jugador', 'Jugador'),
      dePersonaje = (j['de_personaje'] as String?) ?? 'ovejita',
      deColor = j['de_color'] as String?,
      paraNombre = j['para_nombre'] as String?,
      texto = (j['texto'] as String?) ?? '',
      esYo = j['es_yo'] == true,
      creado = DateTime.tryParse('${j['creado']}')?.toLocal();

  final int id;
  final String? de;
  final String deNombre;
  final String dePersonaje;
  final String? deColor;
  final String? paraNombre;
  final String texto;
  final bool esYo;
  final DateTime? creado;
}

/// Una frase que se puede mandar.
class Frase {
  Frase(Map<String, dynamic> j)
    : clave = j['clave'] as String,
      texto = (j['texto'] as String?) ?? '';

  final String clave;
  final String texto;
}

String _motivo(String m) =>
    MensajesServidor.textoDe(m) ??
    switch (m) {
      'espera' => Interfaz.t(
        'rebano.mensajes.espera_un_minuto_para_mandar_otro',
        'Espera un minuto para mandar otro mensaje.',
      ),
      'por_hoy' => Interfaz.t(
        'rebano.mensajes.ya_mandaste_muchos_mensajes_hoy_manana',
        'Ya mandaste muchos mensajes hoy. ¡Mañana más!',
      ),
      'sin_rebano' => Interfaz.t(
        'rebano.mensajes.primero_entra_a_un_rebano',
        'Primero entra a un rebaño.',
      ),
      'not_friends' => Interfaz.t(
        'rebano.mensajes.solo_puedes_escribir_a_tus_amigos',
        'Solo puedes escribir a tus amigos.',
      ),
      _ => Interfaz.t(
        'rebano.mensajes.no_se_pudo_mandar_intenta_de',
        'No se pudo mandar. Intenta de nuevo.',
      ),
    };

/// Elige una frase y la manda (al rebaño si [para] es null, si no a ese
/// amigo). Devuelve true si se mandó.
Future<bool> mandarFrase(
  BuildContext context, {
  String? para,
  String? paraNombre,
}) async {
  final app = AppScope.of(context);
  List<Frase> frases;
  try {
    final r = await app.client.rpc<dynamic>('mensajes_frases');
    frases = [
      for (final f in (r as List? ?? const []))
        Frase(Map<String, dynamic>.from(f as Map)),
    ];
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'mensajes.mandarFrase');
    if (context.mounted) await mostrarAvisoConexion(context);
    return false;
  }
  if (!context.mounted || frases.isEmpty) return false;
  final elegida = await showModalBottomSheet<Frase>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.75,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          children: [
            Row(
              children: [
                const SizedBox(
                  width: 40,
                  height: 40,
                  child: GameImage(sobreImagen),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    para == null
                        ? Interfaz.t(
                            'rebano.mensajes.mensaje_al_rebano',
                            'Mensaje al rebaño',
                          )
                        : Interfaz.f(
                            'rebano.mensajes.mensaje_a',
                            'Mensaje a {1}',
                            [paraNombre],
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, f) in frases.indexed)
                  _FraseChip(
                    frase: f,
                    color: PlayfulColors.cycle[i % PlayfulColors.cycle.length],
                    onTap: () => Navigator.pop(context, f),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  if (elegida == null || !context.mounted) return false;
  Map<String, dynamic> r;
  try {
    final res = await app.client.rpc<dynamic>(
      'mensaje_enviar',
      params: {'p_clave': elegida.clave, 'p_para': para},
    );
    r = res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{};
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'mensajes.mandarFrase');
    if (context.mounted) await mostrarAvisoConexion(context);
    return false;
  }
  if (!context.mounted) return false;
  if (r['ok'] != true) {
    showGameToast(context, _motivo('${r['reason']}'));
    return false;
  }
  unawaited(PushService.notify('mensaje', {'mensaje_id': r['id']}));
  showGameToast(
    context,
    Interfaz.t('rebano.mensajes.mensaje_enviado', '¡Mensaje enviado!'),
  );
  return true;
}

/// Frase para elegir: en niños, botoncito de color con contorno; en el
/// normal, blanco con borde dorado.
class _FraseChip extends StatelessWidget {
  const _FraseChip({
    required this.frase,
    required this.color,
    required this.onTap,
  });

  final Frase frase;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Material(
      color: playful ? color : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: playful ? PlayfulColors.outline : AppColors.gold,
          width: playful ? 2.5 : 1.5,
        ),
      ),
      child: BotonServidor(
        id: 'rebano.mensajes.toque_toque_2',
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              frase.texto,
              maxLines: 1,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: playful ? PlayfulColors.outline : AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Mensajes del rebaño o de amigos (los últimos). Al entrar quedan leídos.
class MensajesScreen extends StatefulWidget {
  const MensajesScreen({super.key, required this.rebano});

  /// true: los del rebaño; false: los de amigos.
  final bool rebano;

  @override
  State<MensajesScreen> createState() => _MensajesScreenState();
}

class _MensajesScreenState extends State<MensajesScreen> {
  Future<List<Mensaje>?>? _lista;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_lista == null) {
      _lista = _cargar();
      // Abrirlos es leerlos: el numerito se apaga ya (el servidor los marca
      // al mandarlos).
      Pendientes.instancia.mensajesLeidos(rebano: widget.rebano);
    }
  }

  Future<List<Mensaje>?> _cargar() async {
    try {
      final r = await AppScope.of(context).client
          .rpc<dynamic>(widget.rebano ? 'mensajes_rebano' : 'mensajes_amigos');
      return [
        for (final m in (r as List? ?? const []))
          Mensaje(Map<String, dynamic>.from(m as Map)),
      ];
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'mensajes.cargar');
      return null;
    }
  }

  Future<void> _recargar() async {
    final f = _cargar();
    setState(() => _lista = f);
    await f;
  }

  Future<void> _mandar() async {
    if (await mandarFrase(context) && mounted) await _recargar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(
                title: widget.rebano
                    ? Interfaz.t(
                        'rebano.mensajes.mensajes_del_rebano',
                        'Mensajes del rebaño',
                      )
                    : Interfaz.t('rebano.mensajes.mensajes_2', 'Mensajes'),
              ),
              Expanded(
                child: FutureBuilder<List<Mensaje>?>(
                  future: _lista,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final lista = snap.data;
                    if (lista == null) {
                      return SinCopiaAviso(
                        texto: Interfaz.t(
                          'rebano.mensajes.para_ver_los_mensajes_hace_f',
                          'Para ver los mensajes hace falta conexión.',
                        ),
                      );
                    }
                    return RefreshIndicator(
                      onRefresh: _recargar,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                        children: [
                          if (lista.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 30),
                              child: Column(
                                children: [
                                  const SizedBox(
                                    width: 110,
                                    height: 110,
                                    child: GameImage(sobreImagen),
                                  ),
                                  const SizedBox(height: 10),
                                  SceneText(
                                    widget.rebano
                                        ? Interfaz.t(
                                            'rebano.mensajes.todavia_no_hay_mensajes_saluda_a',
                                            'Todavía no hay mensajes. ¡Saluda a tu rebaño!',
                                          )
                                        : Interfaz.t(
                                            'rebano.mensajes.todavia_no_tienes_mensajes',
                                            'Todavía no tienes mensajes.',
                                          ),
                                    fontSize: 17,
                                  ),
                                ],
                              ),
                            ),
                          for (final m in lista) _Burbuja(m: m),
                        ],
                      ),
                    );
                  },
                ),
              ),
              // Desde amigos, los mensajes se mandan desde cada amigo.
              if (widget.rebano)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: AppButton(
                    id: 'rebano.mensajes.mandar_un_mensaje',
                    label: Interfaz.t(
                      'rebano.mensajes.mandar_un_mensaje_2',
                      'Mandar un mensaje',
                    ),
                    color: PlayfulColors.green,
                    onPressed: _mandar,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Burbuja extends StatelessWidget {
  const _Burbuja({required this.m});

  final Mensaje m;

  static String _cuando(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return Interfaz.t('rebano.mensajes.recien', 'recién');
    if (d.inMinutes < 60) {
      return Interfaz.f('rebano.mensajes.hace_min', 'hace {1} min', [
        d.inMinutes,
      ]);
    }
    if (d.inHours < 24) {
      return Interfaz.f('rebano.mensajes.hace_h', 'hace {1} h', [d.inHours]);
    }
    return Interfaz.f('rebano.mensajes.hace_d', 'hace {1} d', [d.inDays]);
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final quien = m.esYo
        ? (m.paraNombre == null
              ? Interfaz.t('rebano.mensajes.tu', 'Tú')
              : Interfaz.f('rebano.mensajes.tu_2', 'Tú → {1}', [m.paraNombre]))
        : m.deNombre;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        decoration: e.tarjeta(destacar: m.esYo),
        child: Row(
          children: [
            PlayerAvatar(
              characterId: m.dePersonaje,
              colorId: m.deColor,
              size: 42,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          quien,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: e.suave,
                        ),
                      ),
                      Text(_cuando(m.creado), maxLines: 1, style: e.suave),
                    ],
                  ),
                  Text(
                    m.texto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: e.nombre,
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
