import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/player_avatar.dart';
import '../../core/ui/scene_text.dart';
import 'desafio_repository.dart';
import 'insignia.dart';
import 'liga.dart';
import 'mini_turno_screen.dart';
import '../../core/errores/errores.dart';
import 'boton_revancha.dart';
import 'portada_juego.dart';
import '../../core/servidor/mensajes_servidor.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/pantalla_servidor.dart';

part 'partes/desafiar.dart';

/// Elegir a qué amigo desafiar en Trivia o en ¡A girar!.
class ElegirAmigoScreen extends StatefulWidget {
  const ElegirAmigoScreen({super.key, required this.juego});

  final JuegoDesafio juego;

  @override
  State<ElegirAmigoScreen> createState() => _ElegirAmigoScreenState();
}

class _ElegirAmigoScreenState extends State<ElegirAmigoScreen> {
  Future<(List<AmigoDesafio>, int)>? _datos;

  /// Las etiquetas «En 5 h» se actualizan solas.
  Timer? _reloj;

  @override
  void initState() {
    super.initState();
    DesafioRepository.cambios.addListener(_recargar);
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    DesafioRepository.cambios.removeListener(_recargar);
    _reloj?.cancel();
    super.dispose();
  }

  void _recargar() {
    if (mounted) setState(() => _datos = _cargar());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _datos ??= _cargar();
  }

  Future<(List<AmigoDesafio>, int)> _cargar() async {
    final repo = DesafioRepository(AppScope.of(context).client);
    final perlas = await misPerlas(context);
    final amigos = await repo.amigos(widget.juego);
    return (amigos, perlas);
  }

  Future<void> _desafiar(AmigoDesafio a, int misPerlas) async {
    final jugado = await desafiarAmigo(
      context,
      widget.juego,
      a,
      misPerlas: misPerlas,
      revancha: a.puedeRevancha(widget.juego),
    );
    if (jugado && mounted) Navigator.of(context).pop();
  }

  Future<void> _azar() async {
    final jugado = await desafiarAzar(context, widget.juego);
    if (jugado && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final playful = AppStyleData.of(context).isPlayful;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(
                title: Interfaz.f(
                  'desafio.elegir_amigo_screen.desafiar',
                  'Desafiar · {1}',
                  [widget.juego.nombre],
                ),
              ),
              Expanded(
                child: FutureBuilder<(List<AmigoDesafio>, int)>(
                  future: _datos,
                  builder: (context, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError || snap.data == null) {
                      return SinCopiaAviso(
                        texto: Interfaz.t(
                          'desafio.elegir_amigo_screen.para_desafiar_a_un_amigo_hac',
                          'Para desafiar a un amigo hace falta conexión a internet.',
                        ),
                      );
                    }
                    final (amigos, misPerlas) = snap.data!;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                      children: [
                        SceneText(
                          playful
                              ? Interfaz.t(
                                  'desafio.elegir_amigo_screen.elige_a_quien_desafiar',
                                  '¡ELIGE A QUIÉN DESAFIAR!',
                                )
                              : Interfaz.t(
                                  'desafio.elegir_amigo_screen.elige_a_quien_desafiar_2',
                                  'Elige a quién desafiar',
                                ),
                          fontSize: playful ? 22 : 18,
                          letterSpacing: playful ? 1.5 : 0.3,
                          textAlign: playful
                              ? TextAlign.center
                              : TextAlign.start,
                        ),
                        const SizedBox(height: 6),
                        SceneText(
                          widget.juego.reglas,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        const SizedBox(height: 14),
                        AppButton(
                          id: 'desafio.elegir_amigo_screen.rival_al_azar',
                          label: Interfaz.t(
                            'desafio.elegir_amigo_screen.rival_al_azar_2',
                            'Rival al azar',
                          ),
                          color: PlayfulColors.purple,
                          onPressed: _azar,
                        ),
                        const SizedBox(height: 8),
                        SceneText(
                          Interfaz.t(
                            'desafio.elegir_amigo_screen.alguien_de_tu_liga_aunque_no',
                            'Alguien de tu liga, aunque no sea tu amigo.',
                          ),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        const SizedBox(height: 14),
                        if (amigos.isEmpty)
                          SinCopiaAviso(
                            texto: Interfaz.t(
                              'desafio.elegir_amigo_screen.todavia_no_tienes_amigos_agr',
                              'Todavía no tienes amigos. Agrégalos en Amigos y desafíos para poder desafiarlos.',
                            ),
                          ),
                        for (final a in amigos)
                          _FilaAmigo(
                            amigo: a,
                            juego: widget.juego,
                            onDesafiar: () => _desafiar(a, misPerlas),
                          ),
                      ],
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
}

class _FilaAmigo extends StatelessWidget {
  const _FilaAmigo({
    required this.amigo,
    required this.juego,
    required this.onDesafiar,
  });

  final AmigoDesafio amigo;
  final JuegoDesafio juego;
  final VoidCallback onDesafiar;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final liga = Liga.dePerlas(amigo.perlas);
    final revancha = amigo.puedeRevancha(juego);
    final String? estado = revancha
        ? null
        : switch (amigo.estado) {
            'pendiente' => Interfaz.t(
              'desafio.elegir_amigo_screen.tienen_un_desafio_en_curso',
              'Tienen un desafío en curso',
            ),
            'jugaron' => Interfaz.f(
              'desafio.elegir_amigo_screen.ya_jugaron_hoy',
              'Ya jugaron hoy · {1}',
              [_cuando(amigo.libreDesde)],
            ),
            'rechazo' => Interfaz.f(
              'desafio.elegir_amigo_screen.no_acepto_tu_desafio',
              'No aceptó tu desafío · {1}',
              [_cuando(amigo.libreDesde)],
            ),
            'no_juega' => Interfaz.t(
              'desafio.elegir_amigo_screen.todavia_no_juega_a_este_juego',
              'Todavía no juega a este juego',
            ),
            _ => null,
          };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: e.tarjeta(),
        child: Row(
          children: [
            PlayerAvatar(
              characterId: amigo.personaje,
              colorId: amigo.color,
              size: 48,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    amigo.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: e.nombre,
                  ),
                  Row(
                    children: [
                      Insignia(liga, size: 26),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          liga.nombre,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: e.suave,
                        ),
                      ),
                    ],
                  ),
                  if (estado != null)
                    Text(
                      estado,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (revancha) ...[
              const SizedBox(width: 10),
              BotonRevancha(hasta: amigo.libreDesde, onTap: onDesafiar),
            ] else if (estado == null) ...[
              const SizedBox(width: 10),
              SizedBox(
                width: 120,
                child: AppButton(
                  id: 'desafio.elegir_amigo_screen.desafiar',
                  label: Interfaz.t(
                    'desafio.elegir_amigo_screen.desafiar_2',
                    'Desafiar',
                  ),
                  // Sin conexión, gris (al tocar explica que hace falta).
                  color: AppScope.of(context).offline
                      ? Colors.grey.shade400
                      : PlayfulColors.orange,
                  compact: true,
                  onPressed: onDesafiar,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
