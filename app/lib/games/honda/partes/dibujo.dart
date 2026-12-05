// Honda: dibujos de Ovi, imágenes y la pantalla de presentación.
part of '../honda_game.dart';

class _Tip extends StatelessWidget {
  const _Tip(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Icon(icon, color: const Color(0xFF5D4037)),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: Color(0xFF3E2723),
            ),
          ),
        ),
      ],
    ),
  );
}

extension _HondaDibujo on _HondaGameState {
  Widget _asset(String clave) =>
      Image(image: Recursos.instance.imagen(clave), fit: BoxFit.contain);

  Widget _img(
    String name, {
    double? w,
    double? h,
    BoxFit fit = BoxFit.contain,
  }) => Image(
    image: Recursos.instance.imagen('$_dir/$name.png'),
    width: w,
    height: h,
    fit: fit,
    gaplessPlayback: true,
  );

  /// Ovejita de frente con la honda colgando de su mano.
  Widget _oviConHonda(String c, double size) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        MascotAvatar(characterId: c, mood: MascotMood.happy, size: size),
        Positioned(
          left: size * 0.71,
          top: size * 0.6,
          width: size * 0.16,
          height: size * 0.46,
          child: _img('ovi-honda-colgando', h: size * 0.46),
        ),
      ],
    ),
  );

  Widget _oviBack(RigLibrary lib) {
    // Entrada: saluda de frente, gira y saca la honda de entre su lana.
    if (_entry < 1.25) {
      final turn = _entry < 1.0 ? 1.0 : 1 - (_entry - 1.0) / 0.25;
      final c = AppScope.maybeOf(context)?.mascot?.characterId ?? 'ovejita';
      return Positioned(
        left: _ovi * _w - _oviH * 0.5,
        top: _oviTop - _oviH * 0.05,
        width: _oviH,
        height: _oviH,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(turn.clamp(0.02, 1.0), 1, 1),
          child: _oviConHonda(c, _oviH),
        ),
      );
    }
    final appear = ((_entry - 1.25) / 0.25).clamp(0.02, 1.0);
    final moving = _oviVel.abs() > 0.05;
    final step = moving ? math.sin(_walk) * 0.3 : 0.0;
    return Positioned(
      left: _ovi * _w - _oviH * 0.36,
      top: _oviTop,
      width: _oviH * 0.72,
      height: _oviH,
      child: Opacity(
        opacity: _flash > 0 && (_flash * 10).floor().isEven ? 0.4 : 1,
        child: Transform(
          alignment: Alignment.center,
          transform: Matrix4.diagonal3Values(appear, 1, 1),
          child: RigPuppet(
            library: lib,
            rig: 'ovi',
            height: _oviH,
            poses: {
              'pierna-izq': RigPose(rot: step),
              'pierna-der': RigPose(rot: -step),
              'cola': RigPose(rot: math.sin(_clock * 6) * 0.2),
              // De espalda no se ve la honda ni las manos: solo mira arriba.
              'honda': const RigPose(hide: true),
              'brazo-izq': const RigPose(hide: true),
              'brazo-der': const RigPose(hide: true),
            },
          ),
        ),
      ),
    );
  }

  Widget _introView() {
    final c = AppScope.of(context).mascot?.characterId ?? 'ovejita';
    return Stack(
      children: [
        Positioned.fill(
          child: Image(
            image: Recursos.instance.imagen('$_dir/fondo-valle-ela.jpg'),
            fit: BoxFit.cover,
          ),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xF2FFFBF0),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFF5D4037), width: 3),
                ),
                child: Column(
                  children: [
                    Text(
                      Interfaz.t(
                        'honda.dibujo.david_y_goliat',
                        'David y Goliat',
                      ),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                    Text(
                      Interfaz.t('honda.dibujo.1_samuel_17', '1 Samuel 17'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF8D6E63),
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      Interfaz.t(
                        'honda.dibujo.goliat_un_gigante_filisteo_se_burlaba',
                        'Goliat, un gigante filisteo, se burlaba del pueblo de Dios y nadie se animaba a enfrentarlo. David, un pastorcito, confió en Dios: con su honda y una piedra lo venció.\n¡Ahora te toca a ti!',
                      ),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.35,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _oviConHonda(c, 150),
                  const SizedBox(width: 8),
                  _img('goliat-ref', h: 150),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xE6FFFFFF),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    _Tip(
                      Icons.swipe_rounded,
                      Interfaz.t(
                        'honda.dibujo.usa_las_flechas_de_abajo_para',
                        'Usa las flechas de abajo para moverte.',
                      ),
                    ),
                    _Tip(
                      Icons.touch_app_rounded,
                      Interfaz.t(
                        'honda.dibujo.alineate_y_toca_el_boton_de',
                        'Alinéate y toca el botón de la piedra para tirar.',
                      ),
                    ),
                    _Tip(
                      Icons.shield_rounded,
                      Interfaz.t(
                        'honda.dibujo.rompe_toda_la_muralla_y_despues',
                        'Rompe toda la muralla y después apúntale a Goliat.',
                      ),
                    ),
                    _Tip(
                      Icons.warning_amber_rounded,
                      Interfaz.t(
                        'honda.dibujo.esquiva_las_rocas_que_tira_goliat',
                        'Esquiva las rocas que tira Goliat.',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              BotonServidor(
                id: 'honda.dibujo.a_jugar',
                child: FilledButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(
                    Interfaz.t('honda.dibujo.a_jugar_2', '¡A jugar!'),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF43A047),
                    foregroundColor: Colors.white,
                    textStyle: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 30,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
