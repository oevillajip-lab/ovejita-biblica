import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/offline/copia_local.dart';
import '../../core/push/push_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/al_volver.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import '../desafio/desafio_repository.dart';
import '../desafio/elegir_amigo_screen.dart';
import '../desafio/insignia.dart';
import '../desafio/perfil_jugador_screen.dart';
import '../desafio/perla.dart';
import '../desafio/liga.dart';
import 'mensajes.dart';
import 'historial_rebano.dart';
import 'rebano_datos.dart';
import 'reto/reto_seccion.dart';
import 'competencia/competencia_tarjeta.dart';
import '../../core/errores/errores.dart';
import '../desafio/boton_revancha.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/globo_aviso.dart';
import '../../core/ui/disposicion/fila_botones.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';
import '../desafio/ranking_screen.dart';
import '../../core/resources/recursos.dart';
import '../../core/ui/icono_juego.dart';

part 'partes/acciones.dart';
part 'partes/vistas.dart';
part 'widgets/piezas.dart';
part 'widgets/escalera_rebano.dart';

/// Mi rebaño: su rango y sus perlas (las que ganan todos los miembros en
/// desafíos), el código para invitar y los miembros, que se pueden desafiar
/// aunque no sean amigos. Sin rebaño: crear uno, entrar con un código o
/// aceptar una invitación.
class RebanoScreen extends StatefulWidget {
  const RebanoScreen({super.key});

  @override
  State<RebanoScreen> createState() => _RebanoScreenState();
}

class _RebanoScreenState extends State<RebanoScreen>
    with AlVolver<RebanoScreen> {
  static String _motivo(String m) =>
      MensajesServidor.textoDe(m) ??
      switch (m) {
        'nombre_corto' => Interfaz.t(
          'rebano.rebano_screen.el_nombre_tiene_que_tener_al',
          'El nombre tiene que tener al menos 3 letras.',
        ),
        'nombre_usado' => Interfaz.t(
          'rebano.rebano_screen.ya_hay_un_rebano_con_ese',
          'Ya hay un rebaño con ese nombre. Prueba con otro.',
        ),
        'ya_tienes' => Interfaz.t(
          'rebano.rebano_screen.ya_estas_en_un_rebano',
          'Ya estás en un rebaño.',
        ),
        'ya_tiene' => Interfaz.t(
          'rebano.rebano_screen.ese_jugador_ya_esta_en_un',
          'Ese jugador ya está en un rebaño.',
        ),
        'lleno' => Interfaz.t(
          'rebano.rebano_screen.ese_rebano_ya_esta_completo',
          'Ese rebaño ya está completo.',
        ),
        'no_existe' => Interfaz.t(
          'rebano.rebano_screen.no_hay_ningun_rebano_con_ese',
          'No hay ningún rebaño con ese código en tu grupo de edad.',
        ),
        'other_group' => Interfaz.t(
          'rebano.rebano_screen.solo_puedes_invitar_a_jugadores_de',
          'Solo puedes invitar a jugadores de tu grupo de edad.',
        ),
        'ya_invitado' => Interfaz.t(
          'rebano.rebano_screen.ya_lo_invitaste_falta_que_responda',
          'Ya lo invitaste: falta que responda.',
        ),
        'rechazo' => Interfaz.t(
          'rebano.rebano_screen.no_acepto_tu_invitacion_podras_volver',
          'No aceptó tu invitación. Podrás volver a invitarlo más tarde.',
        ),
        'limite_dia' => Interfaz.t(
          'rebano.rebano_screen.ya_mandaste_muchas_invitaciones_hoy_vuelve',
          'Ya mandaste muchas invitaciones hoy. Vuelve mañana.',
        ),
        _ => Interfaz.t(
          'rebano.rebano_screen.no_se_pudo_intenta_de_nuevo',
          'No se pudo. Intenta de nuevo.',
        ),
      };

  /// Para las partes que están en otros archivos
  /// (setState solo se puede llamar desde la propia clase).
  void _redibujar(VoidCallback cambio) => setState(cambio);

  Future<(DatosRebano, bool)?>? _datos;
  bool _ocupado = false;

  /// Mensajes del rebaño sin leer (el numerito del sobre) y lo que queda
  /// por hacer: de Pendientes, así cambian al instante en todos lados.
  int get _sinLeer => Pendientes.instancia.sinLeer.rebano;
  SinLeer get _pendiente => Pendientes.instancia.sinLeer;

  /// Pestaña de abajo: miembros (true) o retos (false).
  bool _verMiembros = false;

  /// Al entrar, si hay pedidos para entrar al rebaño, se muestran primero.
  bool _abrirPedidos = true;

  /// Con quién hay un desafío abierto o recién jugado (botón apagado).
  Map<String, EstadoDesafio> _desafiosCon = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_datos == null) {
      _datos = _cargar();
      unawaited(_contarMensajes());
    }
  }

  Future<void> _contarMensajes() =>
      Pendientes.instancia.refrescar(AppScope.of(context));

  void _pendientesCambio() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    Pendientes.instancia.addListener(_pendientesCambio);
  }

  @override
  void dispose() {
    Pendientes.instancia.removeListener(_pendientesCambio);
    super.dispose();
  }

  /// Al volver de una lectura, un reto o los mensajes: se pone al día sin
  /// borrar lo que se ve mientras tanto.
  @override
  void alVolver() {
    unawaited(_contarMensajes());
    unawaited(
      _cargar().then((d) {
        if (mounted && d != null) setState(() => _datos = Future.value(d));
      }),
    );
  }

  Future<void> _recargar() async {
    final f = _cargar();
    setState(() => _datos = f);
    await f;
  }

  Future<void> _responder(InvitacionRebano i, bool aceptar) async {
    Pendientes.instancia.invitacionRespondida();
    await _llamar('rebano_responder', {'p_rebano': i.id, 'p_aceptar': aceptar});
  }

  Future<void> _desafiar(MiembroRebano m) async {
    await desafiarDesdeAmigos(context, m.pid);
    if (mounted) await _recargar();
  }

  /// Revancha del desafío que me hizo (el mismo juego).
  Future<void> _revancha(MiembroRebano m, JuegoDesafio juego) async {
    await pedirRevancha(context, m.pid, juego);
    if (mounted) await _recargar();
  }

  @override
  Widget build(BuildContext context) {
    return AyudaAlEntrar(
      clave: 'rebano',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t(
                    'rebano.rebano_screen.mi_rebano',
                    'Mi rebaño',
                  ),
                ),
                Expanded(
                  child: AbsorbPointer(
                    absorbing: _ocupado,
                    child: FutureBuilder<(DatosRebano, bool)?>(
                      future: _datos,
                      builder: (context, snap) {
                        // Mientras llega lo nuevo, se sigue viendo lo de antes.
                        if (snap.connectionState != ConnectionState.done &&
                            !snap.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        final d = snap.data;
                        if (snap.hasError || d == null) {
                          return SinCopiaAviso(
                            texto: Interfaz.t(
                              'rebano.rebano_screen.tu_rebano_se_descarga_la_pri',
                              'Tu rebaño se descarga la primera vez que entras con conexión.',
                            ),
                          );
                        }
                        final (datos, guardada) = d;
                        final rebano = datos.rebano;
                        if (rebano != null) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (guardada)
                                  Padding(
                                    padding: EdgeInsets.only(bottom: 8),
                                    child: CopiaGuardadaAviso(
                                      texto: Interfaz.t(
                                        'rebano.rebano_screen.sin_conexion_ves_la_ultima_c',
                                        'Sin conexión: ves la última copia de tu rebaño.',
                                      ),
                                    ),
                                  ),
                                Expanded(
                                  child: _conRebano(datos, rebano, guardada),
                                ),
                              ],
                            ),
                          );
                        }
                        return RefreshIndicator(
                          onRefresh: _recargar,
                          child: ListView(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                            children: [
                              if (guardada)
                                Padding(
                                  padding: EdgeInsets.only(bottom: 8),
                                  child: CopiaGuardadaAviso(
                                    texto: Interfaz.t(
                                      'rebano.rebano_screen.sin_conexion_ves_la_ultima_c_2',
                                      'Sin conexión: ves la última copia de tu rebaño.',
                                    ),
                                  ),
                                ),
                              ..._sinRebano(datos, guardada),
                            ],
                          ),
                        );
                      },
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
}
