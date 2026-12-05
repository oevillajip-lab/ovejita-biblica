import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/scene_text.dart';
import '../achievements/achievements_screen.dart';
import '../desafio/desafios_screen.dart';
import '../desafio/insignia.dart';
import '../desafio/perla.dart';
import '../players/players_screen.dart';
import '../rebano/mensajes.dart';
import '../rebano/rebano_screen.dart';
import '../../core/errores/errores.dart';
import '../../core/guias/ayuda_al_entrar.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

/// Dibujo de la campanita (contenido/recursos/assets/iconos/campana.png).
const campanaImagen = 'assets/iconos/campana.png';

/// Cuántos avisos sin leer hay (sin conexión: ninguno).
Future<int> avisosSinLeer(BuildContext context) async {
  final app = AppScope.of(context);
  if (app.offline || app.auth.currentUser == null) return 0;
  try {
    final r = await app.client.rpc<dynamic>('avisos_sin_leer');
    return r is num ? r.toInt() : 0;
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'avisos_screen.avisosSinLeer');
    return 0;
  }
}

/// Botón redondo de la campanita con su numerito.
class CampanaBoton extends StatelessWidget {
  const CampanaBoton({super.key, required this.cuenta, required this.onTap});

  final int cuenta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Semantics(
      button: true,
      label: cuenta > 0
          ? Interfaz.f(
              'avisos.avisos_screen.avisos_nuevos',
              'Avisos, {1} nuevos',
              [cuenta],
            )
          : Interfaz.t('avisos.avisos_screen.avisos_2', 'Avisos'),
      child: BotonServidor(
        id: 'avisos.avisos_screen.toque_toque',
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: playful
                          ? PlayfulColors.outline
                          : AppColors.goldSoft,
                      width: playful ? 3 : 1.5,
                    ),
                  ),
                  child: const GameImage(campanaImagen),
                ),
                Positioned(right: -6, top: -6, child: Globo(cuenta)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Un aviso guardado en el servidor.
class Aviso {
  Aviso(Map<String, dynamic> j)
    : id = (j['id'] as num).toInt(),
      tipo = (j['tipo'] as String?) ?? '',
      titulo = (j['titulo'] as String?) ?? '',
      cuerpo = (j['cuerpo'] as String?) ?? '',
      leido = j['leido'] == true,
      creado = DateTime.tryParse('${j['creado']}')?.toLocal(),
      datos = j['datos'] is Map
          ? Map<String, dynamic>.from(j['datos'] as Map)
          : const {};

  final int id;
  final String tipo;
  final String titulo;
  final String cuerpo;
  bool leido;
  final DateTime? creado;

  /// Datos del aviso (por ejemplo desafio_id, para ir directo a ese desafío).
  final Map<String, dynamic> datos;

  /// Dibujo según el tipo.
  String get dibujo => switch (tipo) {
    'rebano_invitacion' || 'rebano_solicitud' => 'assets/rebanos/rango-1.png',
    'mensaje' || 'mensaje_rebano' => sobreImagen,
    'desafio_resultado' => perlaImagen,
    'desafio' => 'assets/insignias/pastorcito-oro.png',
    _ => campanaImagen,
  };
}

/// La campanita: todos los avisos del juego. Tocar uno lo marca como leído
/// (no se puede desmarcar) y lleva a donde corresponde; se pueden borrar.
class AvisosScreen extends StatefulWidget {
  const AvisosScreen({super.key});

  @override
  State<AvisosScreen> createState() => _AvisosScreenState();
}

class _AvisosScreenState extends State<AvisosScreen> {
  Future<List<Aviso>?>? _lista;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lista ??= _cargar();
  }

  Future<List<Aviso>?> _cargar() async {
    try {
      final r = await AppScope.of(context).client.rpc<dynamic>('avisos_lista');
      return [
        for (final a in (r as List? ?? const []))
          Aviso(Map<String, dynamic>.from(a as Map)),
      ];
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'avisos_screen.cargar');
      return null;
    }
  }

  Future<void> _recargar() async {
    final f = _cargar();
    setState(() => _lista = f);
    await f;
  }

  Future<bool> _llamar(String fn, [Map<String, dynamic>? params]) async {
    try {
      await AppScope.of(context).client.rpc<dynamic>(fn, params: params);
      return true;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'avisos_screen.llamar');
      if (mounted) await mostrarAvisoConexion(context);
      return false;
    }
  }

  Future<void> _abrir(Aviso a) async {
    if (!a.leido && await _llamar('avisos_leer', {'p_id': a.id})) {
      setState(() => a.leido = true);
    }
    if (!mounted) return;
    // Una invitación o solicitud cancelada ya no lleva a ningún lado.
    if (a.tipo == 'rebano_invitacion' || a.tipo == 'amistad') {
      bool vigente;
      try {
        vigente =
            await AppScope.of(context).client
                .rpc<dynamic>('aviso_vigente', params: {'p_id': a.id}) ==
            true;
      } catch (fallo, pila) {
        Errores.anotar(fallo, pila, 'avisos_screen.vigente');
        vigente = true;
      }
      if (!mounted) return;
      if (!vigente) {
        await showGameDialog(
          context,
          title: Interfaz.t(
            'avisos.avisos_screen.ya_no_esta_disponible',
            'Ya no está disponible',
          ),
          message: MensajesServidor.de(
            'aviso_vencido',
            Interfaz.t(
              'avisos.avisos_screen.esta_invitacion_ya_no_esta_disponible',
              'Esta invitación ya no está disponible.',
            ),
          ),
        );
        return;
      }
    }
    final Widget? destino = switch (a.tipo) {
      'rebano_invitacion' || 'rebano_solicitud' => const RebanoScreen(),
      'mensaje_rebano' => const MensajesScreen(rebano: true),
      'mensaje' => const MensajesScreen(rebano: false),
      'amistad' || 'amistad_aceptada' => const PlayersScreen(),
      // Directo a ese desafío: a jugar mi turno o a su resultado.
      'desafio' || 'desafio_resultado' => DesafiosScreen(
        abrir: int.tryParse('${a.datos['desafio_id'] ?? ''}'),
      ),
      'logro' => const AchievementsScreen(),
      _ => null,
    };
    if (destino != null) {
      await Navigator.of(context)
          .push(RutaServidor<void>(builder: (_) => destino));
    }
  }

  Future<void> _borrar(Aviso a) async {
    if (await _llamar('avisos_borrar', {'p_id': a.id}) && mounted) {
      await _recargar();
    }
  }

  Future<void> _leerTodo() async {
    if (await _llamar('avisos_leer') && mounted) await _recargar();
  }

  Future<void> _borrarLeidos() async {
    final si = await showGameDialog(
      context,
      title: Interfaz.t(
        'avisos.avisos_screen.borrar_los_avisos_leidos',
        '¿Borrar los avisos leídos?',
      ),
      message: Interfaz.t(
        'avisos.avisos_screen.los_que_todavia_no_leiste_se',
        'Los que todavía no leíste se quedan.',
      ),
      confirmLabel: Interfaz.t('avisos.avisos_screen.borrar_3', 'Borrar'),
      cancelLabel: Interfaz.t('avisos.avisos_screen.volver', 'Volver'),
      confirmColor: PlayfulColors.red,
    );
    if (si && await _llamar('avisos_borrar') && mounted) await _recargar();
  }

  @override
  Widget build(BuildContext context) {
    return AyudaAlEntrar(
      clave: 'avisos',
      child: Scaffold(
        body: AppBackground(
          showHills: false,
          child: SafeArea(
            child: Column(
              children: [
                GameTopBar(
                  title: Interfaz.t('avisos.avisos_screen.avisos', 'Avisos'),
                ),
                Expanded(
                  child: FutureBuilder<List<Aviso>?>(
                    future: _lista,
                    builder: (context, snap) {
                      if (snap.connectionState != ConnectionState.done) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      final lista = snap.data;
                      if (lista == null) {
                        return SinCopiaAviso(
                          texto: Interfaz.t(
                            'avisos.avisos_screen.para_ver_los_avisos_hace_fal',
                            'Para ver los avisos hace falta conexión.',
                          ),
                        );
                      }
                      final hayNuevos = lista.any((a) => !a.leido);
                      final hayLeidos = lista.any((a) => a.leido);
                      return RefreshIndicator(
                        onRefresh: _recargar,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(14, 4, 14, 20),
                          children: [
                            if (lista.isEmpty)
                              Padding(
                                padding: EdgeInsets.only(top: 40),
                                child: Column(
                                  children: [
                                    SizedBox(
                                      width: 110,
                                      height: 110,
                                      child: GameImage(campanaImagen),
                                    ),
                                    SizedBox(height: 10),
                                    SceneText(
                                      Interfaz.t(
                                        'avisos.avisos_screen.no_tienes_avisos',
                                        'No tienes avisos.',
                                      ),
                                      fontSize: 18,
                                    ),
                                  ],
                                ),
                              ),
                            if (hayNuevos || hayLeidos)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: AppButton(
                                        id: 'avisos.avisos_screen.leer_todos',
                                        label: Interfaz.t(
                                          'avisos.avisos_screen.leer_todos_2',
                                          'Leer todos',
                                        ),
                                        color: PlayfulColors.green,
                                        compact: true,
                                        onPressed: hayNuevos ? _leerTodo : null,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: AppButton(
                                        id: 'avisos.avisos_screen.borrar_leidos',
                                        label: Interfaz.t(
                                          'avisos.avisos_screen.borrar_leidos_2',
                                          'Borrar leídos',
                                        ),
                                        color: PlayfulColors.red,
                                        compact: true,
                                        onPressed: hayLeidos
                                            ? _borrarLeidos
                                            : null,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            for (final a in lista)
                              _FilaAviso(
                                aviso: a,
                                onTap: () => _abrir(a),
                                onBorrar: () => _borrar(a),
                              ),
                          ],
                        ),
                      );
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
}

class _FilaAviso extends StatelessWidget {
  const _FilaAviso({
    required this.aviso,
    required this.onTap,
    required this.onBorrar,
  });

  final Aviso aviso;
  final VoidCallback onTap;
  final VoidCallback onBorrar;

  static String _cuando(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) {
      return Interfaz.t('avisos.avisos_screen.recien', 'recién');
    }
    if (d.inMinutes < 60) {
      return Interfaz.f('avisos.avisos_screen.min', '{1} min', [d.inMinutes]);
    }
    if (d.inHours < 24) return '${d.inHours} h';
    return '${d.inDays} d';
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final nuevo = !aviso.leido;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: BotonServidor(
          id: 'avisos.avisos_screen.toque_borrar',
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
              decoration: e.tarjeta(destacar: nuevo),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: GameImage(aviso.dibujo),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (nuevo) ...[
                              Container(
                                width: 9,
                                height: 9,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE53935),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Expanded(
                              child: Text(
                                aviso.titulo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: e.nombre,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(_cuando(aviso.creado), style: e.suave),
                          ],
                        ),
                        Text(
                          aviso.cuerpo,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: e.suave,
                        ),
                      ],
                    ),
                  ),
                  // Borrar este aviso.
                  BotonServidor(
                    id: 'avisos.avisos_screen.borrar',
                    child: TextButton(
                      onPressed: onBorrar,
                      child: Text(
                        Interfaz.t('avisos.avisos_screen.borrar_2', 'Borrar'),
                        maxLines: 1,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: e.ninos
                              ? PlayfulColors.outline
                              : AppColors.gold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
