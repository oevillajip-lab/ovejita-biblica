import '../../core/guias/ayuda_al_entrar.dart';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/profile/parental_control_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/pin_field.dart';
import '../desafio/insignia.dart';
import '../../core/interfaz/interfaz.dart';

/// Para padres (con el PIN de adulto): qué hizo en la semana y límite de
/// minutos de juego por día. Todo lo guarda y lo hace cumplir el servidor.
class PadresScreen extends StatefulWidget {
  const PadresScreen({super.key});

  @override
  State<PadresScreen> createState() => _PadresScreenState();
}

class _PadresScreenState extends State<PadresScreen> {
  String? _pin;
  Map<String, dynamic>? _datos;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _entrar());
  }

  Future<void> _entrar() async {
    final app = AppScope.of(context);
    try {
      final tienePin = await ParentalControlService(app.client).hasPin();
      if (!mounted) return;
      if (tienePin) {
        _pin = await askParentalPin(
          context,
          message: Interfaz.t(
            'settings.padres_screen.esta_parte_es_para_los_padre',
            'Esta parte es para los padres.',
          ),
        );
        if (_pin == null) {
          if (mounted) Navigator.of(context).pop();
          return;
        }
      }
      await _cargar();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'padres.entrar');
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<void> _cargar() async {
    final r = await AppScope.of(context).client
        .rpc<dynamic>('padres_resumen', params: {'p_pin': _pin});
    if (!mounted) return;
    if (r is Map && r['ok'] == true) {
      setState(() {
        _datos = Map<String, dynamic>.from(r);
        _cargando = false;
      });
      return;
    }
    await showGameDialog(
      context,
      title: Interfaz.t(
        'settings.padres_screen.pin_incorrecto',
        'PIN incorrecto',
      ),
      message: Interfaz.t(
        'settings.padres_screen.vuelve_a_intentarlo',
        'Vuelve a intentarlo.',
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _limite(int? minutos) async {
    try {
      await AppScope.of(context).client.rpc<dynamic>(
        'padres_limite',
        params: {'p_pin': _pin, 'p_minutos': minutos},
      );
      await _cargar();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'padres.limite');
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final d = _datos;
    final limite = (d?['limite_minutos'] as num?)?.toInt();
    return AyudaAlEntrar(
      clave: 'padres',
      flotante: true,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            Interfaz.t('settings.padres_screen.para_padres', 'Para padres'),
          ),
        ),
        body: _cargando
            ? const Center(child: CircularProgressIndicator())
            : d == null
            ? Center(
                child: Text(
                  Interfaz.t(
                    'settings.padres_screen.necesitas_conexion_para_ver',
                    'Necesitas conexión para ver esto.',
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    Interfaz.t(
                      'settings.padres_screen.esta_semana',
                      'Esta semana',
                    ),
                    style: e.nombre,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _dato(
                        e,
                        '${d['capitulos']}',
                        Interfaz.t(
                          'settings.padres_screen.capitulos_leidos',
                          'capítulos leídos',
                        ),
                      ),
                      _dato(
                        e,
                        '${d['historias']}',
                        Interfaz.t(
                          'settings.padres_screen.historias_vistas',
                          'historias vistas',
                        ),
                      ),
                      _dato(
                        e,
                        '${d['desafios']}',
                        Interfaz.t(
                          'settings.padres_screen.desafios',
                          'desafíos',
                        ),
                      ),
                      _dato(
                        e,
                        '${d['preguntas']}',
                        Interfaz.t(
                          'settings.padres_screen.preguntas_acertadas',
                          'preguntas acertadas',
                        ),
                      ),
                      _dato(
                        e,
                        '${d['minutos_hoy']}',
                        Interfaz.t(
                          'settings.padres_screen.minutos_hoy',
                          'minutos hoy',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  for (final dia
                      in (d['dias'] as List? ?? const []).cast<Map>())
                    Text(
                      Interfaz.f(
                        'settings.padres_screen.partidas_min',
                        '{1}: {2} partidas · {3} min',
                        [dia['dia'], dia['partidas'], dia['minutos']],
                      ),
                      style: e.suave,
                    ),
                  const SizedBox(height: 16),
                  Text(
                    Interfaz.t(
                      'settings.padres_screen.tiempo_de_juego_por_dia',
                      'Tiempo de juego por día',
                    ),
                    style: e.nombre,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final m in const [null, 30, 60, 90, 120])
                        ChoiceChip(
                          label: Text(
                            m == null
                                ? Interfaz.t(
                                    'settings.padres_screen.sin_limite',
                                    'Sin límite',
                                  )
                                : Interfaz.f(
                                    'settings.padres_screen.min',
                                    '{1} min',
                                    [m],
                                  ),
                          ),
                          selected: limite == m,
                          onSelected: (_) => _limite(m),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    Interfaz.t(
                      'settings.padres_screen.al_llegar_al_limite_no_se',
                      'Al llegar al límite no se pueden empezar partidas nuevas hasta el otro día. Leer la Biblia siempre se puede.',
                    ),
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _dato(EstiloDesafio e, String valor, String texto) => Container(
    width: 150,
    padding: const EdgeInsets.all(12),
    decoration: e.tarjeta(),
    child: Column(
      children: [
        Text(valor, style: e.nombre.copyWith(fontSize: 26)),
        Text(texto, textAlign: TextAlign.center, style: e.suave),
      ],
    ),
  );
}
