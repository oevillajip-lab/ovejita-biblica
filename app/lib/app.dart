import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/ui/al_volver.dart';
import 'core/accessories/accessory_catalog.dart';
import 'core/app_scope.dart';
import 'core/app_state.dart';
import 'core/servidor/cliente_con_limite.dart';
import 'core/servidor/red.dart';
import 'core/servidor/solo_en_linea.dart';
import 'core/config/env.dart';
import 'core/config/remote_config.dart';
import 'core/content/juegos_datos.dart';
import 'core/content/personajes.dart';
import 'core/errores/errores.dart';
import 'core/interfaz/interfaz.dart';
import 'core/mascot/reacciones.dart';
import 'core/offline/preguntas_guardadas.dart';
import 'core/offline/sesion_guardada.dart';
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
import 'features/bible/bible_repository.dart';
import 'features/cover/cover_screen.dart';
import 'features/desafio/liga.dart';
import 'features/desafio/desafio_repository.dart';
import 'features/home/home_screen.dart';
import 'games/web/juego_web.dart';
import 'features/offline/precargar_pantallas.dart';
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

  /// Los juegos HTML ya se mandaron a bajar en esta apertura.
  bool _juegosWebListos = false;

  /// La cuenta cuyas pantallas para mirar sin conexión ya se mandaron a
  /// bajar en esta apertura.
  String? _pantallasDe;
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
      // Ninguna consulta espera para siempre si se corta la señal.
      httpClient: ClienteConLimite(),
    );
    // Imágenes y armados del juego: lista del servidor y descarga en segundo
    // plano desde ya.
    unawaited(Recursos.instance.iniciar());
    // La Biblia elegida (o la por defecto, si no viene en el juego) se baja
    // en segundo plano: queda lista para leer sin conexión.
    unawaited(
      sinFrenar(
        BibleRepository.elegida(widget.preferences).then((_) {}),
        'app.biblia',
      ),
    );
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
    // La señal se mide sin hacer esperar: sin red se sabe al instante y con
    // señal mala se espera como mucho unos segundos (lo dice el servidor;
    // hasta saberlo, lo de la última vez). Si no es buena, se entra con lo
    // guardado en el teléfono sin consultar nada y se vuelve a probar en
    // segundo plano; el jugador no se entera.
    final guardada = await RemoteConfigService(null).load();
    Red.instancia.configurar(guardada.conexion);
    // Con una copia de la cuenta en el teléfono se entra ya, sin medir la
    // señal antes: se mide por detrás y, si hay internet, todo se pone al
    // día solo. Medir primero hacía esperar hasta que el servidor contestara.
    final usuario = client.auth.currentUser;
    final conCopia =
        usuario != null && await SesionGuardada.load(usuario.id) != null;
    final red = conCopia
        ? EstadoRed.mala
        : await Red.instancia.medir(client);
    final config = red == EstadoRed.buena
        ? await RemoteConfigService(client).load()
        : guardada;
    Red.instancia.configurar(config.conexion);
    SoloEnLinea.configurar(config.conexion);
    // Escala y nombres de las ligas de desafíos (del servidor).
    Liga.configurar(config.ligas);
    // Qué juegos se pueden desafiar (del servidor).
    JuegoDesafio.cargar(config.desafios);
    final state = AppState(
      client: client,
      config: config,
      preferences: widget.preferences,
    );
    // Una consulta que no llegó: se mide la conexión (sin molestar) y, si
    // hace falta, la app sigue sin ella.
    Red.instancia.alFallarConsulta = state.senalDudosa;
    try {
      await state.start(sinConexion: red != EstadoRed.buena);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'app.boot_start');
    }
    if (conCopia) unawaited(_ponerAlDia(state, client));
    // Personajes, escenas y dibujos de los juegos (del teléfono o del
    // servidor): se espera poco; lo que falte se sigue cargando por detrás
    // y la pantalla se actualiza sola.
    await Future.wait([
      sinFrenar(Personajes.load(), 'app.personajes'),
      sinFrenar(JuegosDatos.load(), 'app.juegos_datos'),
      sinFrenar(Reacciones.load(), 'app.reacciones'),
      sinFrenar(Interfaz.instance.cargar(), 'app.interfaz'),
    ]).timeout(Red.instancia.espera, onTimeout: () => const []);
    // Si el servidor publica otra interfaz (textos, botones), se toma sola.
    Recursos.instance.addListener(_interfazAlDia);
    state.addListener(_desbloqueados);
    if (mounted) setState(() => _state = state);
    _desbloqueados();
  }

  /// Ya adentro con lo guardado: mide la señal por detrás y, si hay internet,
  /// la app se actualiza sola y se guarda la configuración del servidor para
  /// la próxima vez.
  Future<void> _ponerAlDia(AppState state, SupabaseClient client) async {
    await state.checkConnection();
    if (state.offline) return;
    await RemoteConfigService(client).load();
  }

  /// Lo desbloqueado se descarga apenas se gana: el mapa de cada zona y los
  /// accesorios del jugador.
  void _desbloqueados() {
    final state = _state;
    if (state == null) return;
    // Con conexión, los juegos HTML se bajan todos por detrás (una vez por
    // apertura): así después se juegan sin internet.
    if (!state.offline && !_juegosWebListos) {
      _juegosWebListos = true;
      unawaited(prepararJuegosWeb(state.config));
    }
    // Y todo lo que se puede mirar (rebaño, liga, rankings, misiones…):
    // cada pantalla abre al instante y sin internet muestra lo último.
    final cuenta = state.auth.currentUser?.id;
    if (state.stage == AppStage.ready &&
        !state.offline &&
        cuenta != null &&
        cuenta != _pantallasDe) {
      _pantallasDe = cuenta;
      unawaited(precargarPantallas(state));
    }
    // Música de fondo de niños (hasta 11 años) o de jóvenes y adultos:
    // cambia apenas se cambia el rango de edad.
    // La voz de la ovejita según la mascota elegida (voz.json → por_personaje).
    Voz.instancia.personaje = state.mascot?.characterId;
    final ninos = state.ageGroup.isKid;
    if (ninos != _musicaNinos) {
      _musicaNinos = ninos;
      unawaited(Musica.instance.fondo(ninos: ninos));
    }
    // También los mundos que siguen (mundos_adelante, del servidor): si se
    // abren y después se pierde la señal, el mapa ya está en el teléfono.
    final hasta =
        state.zonesUnlocked + PreguntasGuardadas.instancia.mundosAdelante;
    Recursos.instance.desbloquear([for (var z = 1; z <= hasta; z++) 'zona-$z']);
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
        navigatorObservers: [_voz, rutasObservadas],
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
