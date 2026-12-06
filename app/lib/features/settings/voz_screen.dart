import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/sound/voz.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/interfaz/boton_servidor.dart';
import '../../core/interfaz/interfaz.dart';

/// Ajustes → Voz de la ovejita: qué tan rápido lee y con cuál de las voces
/// del teléfono. Si el servidor fija la voz (voz.json, «forzar»), se avisa
/// y no se cambia.
class VozScreen extends StatefulWidget {
  const VozScreen({super.key});

  @override
  State<VozScreen> createState() => _VozScreenState();
}

class _VozScreenState extends State<VozScreen> {
  static String get _prueba => Interfaz.t(
    'settings.voz_screen.hola_soy_tu_ovejita_asi_leo',
    '¡Hola! Soy tu ovejita. Así leo las historias de la Biblia.',
  );

  List<({String nombre, String idioma})>? _voces;
  bool _fija = false;
  late double _velocidad;

  @override
  void initState() {
    super.initState();
    _velocidad = Voz.instancia.velocidad;
    unawaited(_cargar());
  }

  Future<void> _cargar() async {
    final fija = await Voz.instancia.servidorFuerza();
    final voces = await Voz.instancia.voces();
    if (!mounted) return;
    setState(() {
      _fija = fija;
      _voces = voces;
      _velocidad = Voz.instancia.velocidad;
    });
  }

  /// «es-US · voz 3»: los nombres del teléfono son códigos poco claros.
  String _nombre(int i, ({String nombre, String idioma}) v) {
    final pais = switch (v.idioma.split(RegExp('[-_]')).elementAtOrNull(1)) {
      'US' => Interfaz.t(
        'settings.voz_screen.latina_ee_uu',
        'Latina (EE. UU.)',
      ),
      'MX' => Interfaz.t('settings.voz_screen.mexico', 'México'),
      'ES' => Interfaz.t('settings.voz_screen.espana', 'España'),
      '419' => Interfaz.t('settings.voz_screen.latinoamerica', 'Latinoamérica'),
      'AR' => Interfaz.t('settings.voz_screen.argentina', 'Argentina'),
      'CO' => Interfaz.t('settings.voz_screen.colombia', 'Colombia'),
      final String otro => otro,
      null => Interfaz.t('settings.voz_screen.espanol', 'Español'),
    };
    return Interfaz.f('settings.voz_screen.voz_2', 'Voz {1} · {2}', [
      i + 1,
      pais,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final voces = _voces;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(
                title: Interfaz.t(
                  'settings.voz_screen.voz_de_la_ovejita',
                  'Voz de la ovejita',
                ),
              ),
              Expanded(
                child: voces == null
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        children: [
                          if (_fija)
                            _Tarjeta(
                              child: Text(
                                Interfaz.t(
                                  'settings.voz_screen.por_ahora_la_voz_la_elige',
                                  'Por ahora la voz la elige el juego para todos.',
                                ),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          _Tarjeta(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  Interfaz.t(
                                    'settings.voz_screen.velocidad',
                                    'Velocidad',
                                  ),
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Row(
                                  children: [
                                    const Icon(Icons.slow_motion_video),
                                    Expanded(
                                      child: Slider(
                                        value: _velocidad.clamp(0.2, 0.8),
                                        min: 0.2,
                                        max: 0.8,
                                        divisions: 12,
                                        onChanged: _fija
                                            ? null
                                            : (v) => setState(
                                                () => _velocidad = v,
                                              ),
                                        onChangeEnd: (v) => unawaited(
                                          Voz.instancia.cambiarVelocidad(v),
                                        ),
                                      ),
                                    ),
                                    const Icon(Icons.speed),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          _Tarjeta(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  Interfaz.t('settings.voz_screen.voz', 'Voz'),
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                ValueListenableBuilder<String?>(
                                  valueListenable: Voz.instancia.vozJugador,
                                  builder: (context, elegida, _) =>
                                      RadioGroup<String?>(
                                        groupValue: elegida,
                                        onChanged: (v) {
                                          if (_fija) return;
                                          unawaited(_elegir(v));
                                        },
                                        child: Column(
                                          children: [
                                            RadioListTile<String?>(
                                              value: null,
                                              enabled: !_fija,
                                              title: Text(
                                                Interfaz.t(
                                                  'settings.voz_screen.la_que_elige_el_juego',
                                                  'La que elige el juego',
                                                ),
                                              ),
                                            ),
                                            for (final (i, v) in voces.indexed)
                                              RadioListTile<String?>(
                                                value: v.nombre,
                                                enabled: !_fija,
                                                title: Text(_nombre(i, v)),
                                              ),
                                          ],
                                        ),
                                      ),
                                ),
                                if (voces.isEmpty)
                                  Text(
                                    Interfaz.t(
                                      'settings.voz_screen.este_telefono_no_tiene_otras_voces',
                                      'Este teléfono no tiene otras voces en español.',
                                    ),
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          BotonServidor(
                            id: 'settings.voz_screen.probar_la_voz',
                            child: FilledButton.icon(
                              onPressed: () => unawaited(
                                Voz.instancia.leer(_prueba, duenio: this),
                              ),
                              icon: const Icon(Icons.record_voice_over),
                              label: Text(
                                Interfaz.t(
                                  'settings.voz_screen.probar_la_voz_2',
                                  'Probar la voz',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            Interfaz.t(
                              'settings.voz_screen.para_voces_mas_naturales_en_el',
                              'Para voces más naturales, en el teléfono: Ajustes → Accesibilidad → Texto a voz → instalar datos de voz en español.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(color: TextoFondo.suave(context)),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _elegir(String? v) async {
    await Voz.instancia.cambiarVoz(v);
    await Voz.instancia.leer(_prueba, duenio: this);
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.goldSoft),
    ),
    child: child,
  );
}
