import '../../core/guias/ayuda_al_entrar.dart';
import 'reto/semilla.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/push/push_service.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import '../desafio/insignia.dart';
import '../desafio/liga.dart';
import '../desafio/perfil_jugador_screen.dart';
import '../desafio/perla.dart';
import 'historial_rebano.dart';
import 'rebano_datos.dart';
import 'rebano_screen.dart';
import 'reto/titulo_brillante.dart';
import '../../core/errores/errores.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';

/// Abre la ficha de un rebaño (o «Mi rebaño» si es el mío).
Future<void> abrirRebano(BuildContext context, int id) =>
    Navigator.of(context)
        .push(RutaServidor<void>(builder: (_) => RebanoFichaScreen(id: id)));

/// Ficha de cualquier rebaño de mi liga, como la de un clan: sello del rango,
/// perlas, puesto y miembros (cada uno con su división y lo que aportó). Se
/// toca un miembro para ver su perfil. Sin rebaño, se puede pedir entrar.
class RebanoFichaScreen extends StatefulWidget {
  const RebanoFichaScreen({super.key, required this.id});

  final int id;

  @override
  State<RebanoFichaScreen> createState() => _RebanoFichaScreenState();
}

class _RebanoFichaScreenState extends State<RebanoFichaScreen> {
  Future<FichaRebano?>? _ficha;
  bool _pidiendo = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ficha ??= _cargar();
  }

  Future<FichaRebano?> _cargar() async {
    try {
      final r = await AppScope.of(context).client
          .rpc<dynamic>('rebano_ver', params: {'p_id': widget.id});
      return r is Map ? FichaRebano(Map<String, dynamic>.from(r)) : null;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'rebano_ficha_screen.cargar');
      return null;
    }
  }

  Future<void> _pedir(FichaRebano f) async {
    setState(() => _pidiendo = true);
    Map<String, dynamic>? r;
    try {
      final res = await AppScope.of(context).client
          .rpc<dynamic>('rebano_pedir', params: {'p_rebano': widget.id});
      r = res is Map ? Map<String, dynamic>.from(res) : null;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'rebano_ficha_screen.pedir');
      if (mounted) await mostrarAvisoConexion(context);
    }
    if (!mounted) return;
    setState(() => _pidiendo = false);
    if (r?['ok'] == true) {
      unawaited(
        PushService.notify('rebano_solicitud', {'rebano_id': widget.id}),
      );
      showGameToast(
        context,
        Interfaz.f(
          'rebano.rebano_ficha_screen.pedido_enviado_al_pastor_de',
          'Pedido enviado al pastor de «{1}».',
          [f.rebano.nombre],
        ),
      );
      setState(() => _ficha = _cargar());
    } else if (r != null) {
      showGameToast(context, switch ('${r['reason']}') {
        'lleno' => Interfaz.t(
          'rebano.rebano_ficha_screen.este_rebano_ya_esta_completo',
          'Este rebaño ya está completo.',
        ),
        'ya_tienes' => Interfaz.t(
          'rebano.rebano_ficha_screen.ya_estas_en_un_rebano',
          'Ya estás en un rebaño.',
        ),
        'ya_pedido' => Interfaz.t(
          'rebano.rebano_ficha_screen.ya_pediste_entrar_falta_que_el',
          'Ya pediste entrar: falta que el pastor responda.',
        ),
        _ => Interfaz.t(
          'rebano.rebano_ficha_screen.no_se_pudo_intenta_de_nuevo',
          'No se pudo. Intenta de nuevo.',
        ),
      });
      // La ficha se actualiza (por ejemplo, «Pedido enviado»).
      setState(() => _ficha = _cargar());
    }
  }

  void _perfil(Rebano r, MiembroRebano m) {
    final ids = [for (final x in r.miembros) x.pid];
    unawaited(
      Navigator.of(context).push(
        RutaServidor<void>(
          builder: (_) =>
              PerfilJugadorScreen(jugadores: ids, inicial: ids.indexOf(m.pid)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AyudaAlEntrar(
      clave: 'ficha_rebano',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'rebano.rebano_ficha_screen.rebano',
                    'Rebaño',
                  ),
                ),
                Expanded(
                  child: FutureBuilder<FichaRebano?>(
                    future: _ficha,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final f = snap.data;
                      if (f == null) {
                        return SinCopiaAviso(
                          texto: Interfaz.t(
                            'rebano.rebano_ficha_screen.para_ver_este_rebano_hace_fa',
                            'Para ver este rebaño hace falta conexión.',
                          ),
                        );
                      }
                      return _contenido(f);
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _contenido(FichaRebano f) {
    final e = EstiloDesafio.de(context);
    final r = f.rebano;
    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: e.tarjeta(destacar: true),
          child: Row(
            children: [
              BotonServidor(
                id: 'rebano.rebano_ficha_screen.toque_emblema',
                child: GestureDetector(
                  onTap: () => mostrarEscaleraRebano(context, perlas: r.perlas),
                  child: EmblemaRebano(rango: f.rangos.de(r.rango), size: 104),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.nombre,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: e.nombre,
                    ),
                    Text('#${r.codigo}', maxLines: 1, style: e.suave),
                    const SizedBox(height: 6),
                    PerlaCuenta(r.perlas, size: 30, color: e.texto),
                    const SizedBox(height: 4),
                    TituloBrillante(
                      nombre: '${f.titulo['nombre'] ?? 'Sembradores'}',
                      color: '${f.titulo['color'] ?? 'gris'}',
                      icono: f.titulo['icono'] as String?,
                    ),
                    Row(
                      children: [
                        SemillaCuenta(f.semillas, color: e.texto),
                        Flexible(
                          child: TextoUnaLinea(
                            Interfaz.f(
                              'rebano.rebano_ficha_screen.en_total_este_mes',
                              ' en total · {1} este mes',
                              [f.semillasMes],
                            ),
                            estilo: e.suave,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      Interfaz.f(
                        'rebano.rebano_ficha_screen.miembros',
                        '{1}{2}/{3} miembros',
                        [
                          r.puesto == null
                              ? ''
                              : Interfaz.f(
                                  'rebano.rebano_ficha_screen.puesto',
                                  'Puesto {1} · ',
                                  [r.puesto],
                                ),
                          r.miembros.length,
                          f.maxMiembros,
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: e.suave,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        HistorialRebano(rebanoId: r.id, rangos: f.rangos),
        const SizedBox(height: 12),
        if (f.esMio)
          AppButton(
            id: 'rebano.rebano_ficha_screen.ir_a_mi_rebano',
            label: Interfaz.t(
              'rebano.rebano_ficha_screen.ir_a_mi_rebano_2',
              'Ir a mi rebaño',
            ),
            color: PlayfulColors.green,
            onPressed: () => Navigator.of(context).pushReplacement(
              RutaServidor<void>(builder: (_) => const RebanoScreen()),
            ),
          )
        else if (f.yaPedi)
          SceneText(
            Interfaz.t(
              'rebano.rebano_ficha_screen.pedido_enviado_espera_a_que',
              'Pedido enviado: espera a que el pastor acepte.',
            ),
            fontSize: 15,
            fontWeight: FontWeight.w700,
          )
        else if (f.puedoPedir)
          AppButton(
            id: 'rebano.rebano_ficha_screen.pedir_entrar',
            label: Interfaz.t(
              'rebano.rebano_ficha_screen.pedir_entrar_2',
              'Pedir entrar',
            ),
            color: PlayfulColors.green,
            busy: _pidiendo,
            onPressed: () => _pedir(f),
          ),
        const SizedBox(height: 8),
        for (final (i, m) in r.miembros.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: Colors.transparent,
              child: BotonServidor(
                id: 'rebano.rebano_ficha_screen.toque_pastor',
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _perfil(r, m),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
                    decoration: e.tarjeta(destacar: m.esYo),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 30,
                          child: SceneText('${i + 1}', fontSize: 18),
                        ),
                        PlayerAvatar(
                          characterId: m.personaje,
                          colorId: m.color,
                          size: 44,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.esYo
                                    ? Interfaz.f(
                                        'rebano.rebano_ficha_screen.tu',
                                        '{1} (tú)',
                                        [m.nombre],
                                      )
                                    : m.nombre,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: e.nombre,
                              ),
                              Text(
                                [
                                  if (m.esDueno)
                                    Interfaz.t(
                                      'rebano.rebano_ficha_screen.pastor',
                                      'Pastor',
                                    ),
                                  if (m.online)
                                    Interfaz.t(
                                      'rebano.rebano_ficha_screen.en_linea',
                                      'En línea',
                                    ),
                                ].join(' · '),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: e.suave,
                              ),
                            ],
                          ),
                        ),
                        Insignia(Liga.dePerlas(m.perlasLiga), size: 30),
                        const SizedBox(width: 6),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            PerlaCuenta(m.perlas, size: 20, color: e.texto),
                            SemillaCuenta(m.semillas, size: 13, color: e.texto),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
