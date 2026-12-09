import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/accessories/accessory_catalog.dart';
import 'core/app_scope.dart';
import 'core/app_state.dart';
import 'core/config/env.dart';
import 'core/config/remote_config.dart';
import 'core/content/juegos_datos.dart';
import 'core/content/personajes.dart';
import 'core/errores/errores.dart';
import 'core/interfaz/interfaz.dart';
import 'core/mascot/reacciones.dart';
import 'core/profile/age_group.dart';
import 'core/resources/recursos.dart';
import 'core/settings/app_preferences.dart';
import 'core/sound/musica.dart';
import 'core/sound/sonidos.dart';
import 'core/sound/vibrar.dart';
import 'core/sound/voz.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/temas.dart';
import 'core/update/update_service.dart';
import 'features/auth/welcome_screen.dart';
import 'features/cover/cover_screen.dart';
import 'features/desafio/liga.dart';
import 'features/home/home_screen.dart';
import 'features/offline/sin_conexion_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/profile/completar_perfil_screen.dart';

/// Raíz de la app "Ovi: aventura bíblica".
///
/// Muestra la portada mientras se conecta; después, según el jugador:
/// bienvenida (sin sesión), creación del personaje o inicio. Aplica el estilo
/// de su rango de edad.
class OviApp extends StatefulWidget {
  const OviApp({super.key, required this.preferences});

  final AppPreferences preferences;

  @override
  State<OviApp> createState() => _OviAppState();
}

class _OviAppState extends State<OviApp> {
  AppState? _state;
  late final VoidCallback _listenerMusica;
  bool _cargandoInterfaz = false;

  @override
  void initState() {
    super.initState();
    _listenerMusica = () => unawaited(Musica.instance.ajusteCambiado());
    widget.preferences.addListener(_listenerMusica);
    _boot();
  }

  Future<void> _boot() async {
    await Supabase.initialize(
      url: Env.supabaseUrl,
      publishableKey: Env.supabasePublishableKey,
    );
    // Imágenes y armados del juego: lista del servidor y descarga en segundo
    // plano desde ya.
    unawaited(Recursos.instance.iniciar());
    // Instaladores de actualizaciones anteriores: ya no hacen falta.
    unawaited(UpdateService.limpiarDescargas());
    // Sonidos: los que trae el juego o los que cambie el servidor.
    Sonidos.instance.encendidos = () => widget.preferences.sounds;
    Vibrar.encendida = () => widget.preferences.vibration;
    unawaited(Sonidos.instance.cargar());
    Musica.instance.encendida = () => widget.preferences.music;
    // La música de fondo suena desde la portada (con la edad del último
    // uso); al entrar, el inicio la confirma con la edad del perfil.
    unawaited(Musica.instance.fondo(ninos: _rememberedAge.isKid));
    final client = Supabase.instance.client;
    final config = await RemoteConfigService(client).load();
    // Escala y nombres de las ligas de desafíos (del servidor).
    Liga.configurar(config.ligas);
    final state = AppState(
      client: client,
      config: config,
      preferences: widget.preferences,
    );
    try {
      await state.start();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app.boot_start');
    }
    // Personajes, escenas y dibujos de los juegos (locales o del servidor)
    // sin frenar si falta alguno en modo sin conexión.
    await Future.wait([
      Personajes.load().catchError((_) {}),
      JuegosDatos.load().catchError((_) {}),
      Reacciones.load().catchError((_) {}),
      Interfaz.instance.cargar().catchError((_) {}),
    ]);
    // Si el servidor publica otra interfaz (textos, botones), se toma sola.
    Recursos.instance.addListener(_interfazAlDia);
    state.addListener(_desbloqueados);
    if (mounted) setState(() => _state = state);
    _desbloqueados();
  }

  /// Lo desbloqueado se descarga apenas se gana: el mapa de cada zona y los
  /// accesorios del jugador.
  void _desbloqueados() {
    final state = _state;
    if (state == null) return;
    // Música de fondo de niños (hasta 11 años) o de jóvenes y adultos:
    // cambia apenas se cambia el rango de edad.
    // La voz de la ovejita según la mascota elegida (voz.json → por_personaje).
    Voz.instancia.personaje = state.mascot?.characterId;
    final ninos = state.ageGroup.isKid;
    if (ninos != _musicaNinos) {
      _musicaNinos = ninos;
      unawaited(Musica.instance.fondo(ninos: ninos));
    }
    Recursos.instance.desbloquear([
      for (var z = 1; z <= state.zonesUnlocked; z++) 'zona-$z',
    ]);
    final owned = {
      for (final e in state.ownedAccessories.entries)
        if (e.value > 0) e.key,
    };
    if (!setEquals(owned, _accesoriosBajados)) {
      _accesoriosBajados = owned;
      unawaited(AccessoryCatalog.prefetchOwned(owned));
    }
  }

  Set<String>? _accesoriosBajados;

  /// Último fondo musical pedido según la edad (null: todavía ninguno).
  bool? _musicaNinos;

  /// Mientras se conecta no hay estado; este aviso vacío ocupa su lugar para
  /// que el árbol de widgets sea siempre el mismo y la animación de la
  /// portada no se reinicie al terminar de conectar.
  final _idle = ValueNotifier<int>(0);

  /// La voz se calla al cambiar de pantalla.
  final _voz = VozAlNavegar();

  /// Edad recordada del último uso (o 7 a 11 la primera vez).
  AgeGroup get _rememberedAge {
    final saved = widget.preferences.lastAgeGroup;
    return saved == null ? AgeGroup.kids7to11 : AgeGroup.fromDb(saved);
  }

  @override
  void dispose() {
    widget.preferences.removeListener(_listenerMusica);
    Recursos.instance.removeListener(_interfazAlDia);
    _state?.removeListener(_desbloqueados);
    _idle.dispose();
    super.dispose();
  }

  void _interfazAlDia() {
    if (_cargandoInterfaz) return;
    _cargandoInterfaz = true;
    unawaited(
      Interfaz.instance.cargar().whenComplete(() => _cargandoInterfaz = false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    return ListenableBuilder(
      listenable: Listenable.merge([
        state ?? _idle,
        Temas.instancia,
        Interfaz.instance,
      ]),
      builder: (context, _) => MaterialApp(
        title: Interfaz.t('app.dart.app.ovi_ab', 'OVI: AB'),
        debugShowCheckedModeBanner: false,
        // El tema que eligió el jugador (el de niños viene puesto).
        theme: AppTheme.de(Temas.instancia.actual),
        navigatorObservers: [_voz],
        builder: (context, child) => AppScope(state: state, child: child!),
        home:
            state == null || !state.coverDone || state.stage == AppStage.loading
            ? CoverScreen(key: const ValueKey('portada'), state: state)
            : switch (state.stage) {
                AppStage.signedOut => WelcomeScreen(state: state),
                AppStage.onboarding => OnboardingScreen(state: state),
                AppStage.sinConexion => SinConexionScreen(state: state),
                // Nombre, ovejita y cumpleaños son obligatorios.
                _ when state.perfilIncompleto => CompletarPerfilScreen(
                  state: state,
                ),
                _ => HomeScreen(state: state),
              },
      ),
    );
  }
}
