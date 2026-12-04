import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/mascot/mascot_mood.dart';
import '../../core/offline/copia_local.dart';
import '../../core/theme/app_style.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/app_button.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/game_dialog.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/nav_buttons.dart';
import '../../core/ui/numeros.dart';
import '../../core/ui/scene_text.dart';
import '../mascot/ovejita_escena.dart';
import '../niveles/niveles.dart';
import 'desafio_repository.dart';
import '../bible/progreso_biblia.dart';
import 'insignia.dart';
import 'liga.dart';
import 'perla.dart';
import '../rebano/rebano_ficha_screen.dart';
import 'portada_juego.dart';

/// Perfil de un jugador (de cualquiera, sea o no amigo): su ovejita con
/// accesorios, pasos, liga del modo desafío y victorias por juego. Con las
/// flechas se pasa al anterior o al siguiente de la lista.
class PerfilJugadorScreen extends StatefulWidget {
  const PerfilJugadorScreen({
    super.key,
    required this.jugadores,
    this.inicial = 0,
  });

  /// Ids de los jugadores de la lista, en orden.
  final List<String> jugadores;
  final int inicial;

  @override
  State<PerfilJugadorScreen> createState() => _PerfilJugadorScreenState();
}

class _PerfilJugadorScreenState extends State<PerfilJugadorScreen> {
  late final PageController _paginas = PageController(
    initialPage: widget.inicial,
  );
  late int _actual = widget.inicial;

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  void _ir(int i) => _paginas.animateToPage(
    i,
    duration: const Duration(milliseconds: 280),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final total = widget.jugadores.length;
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              const GameTopBar(title: 'Perfil'),
              Expanded(
                child: PageView.builder(
                  controller: _paginas,
                  itemCount: total,
                  onPageChanged: (i) => setState(() => _actual = i),
                  itemBuilder: (_, i) => _Perfil(pid: widget.jugadores[i]),
                ),
              ),
              if (total > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                  child: Row(
                    children: [
                      Opacity(
                        opacity: _actual > 0 ? 1 : 0.35,
                        child: RoundIconButton(
                          icon: Icons.arrow_back_rounded,
                          tooltip: 'Anterior',
                          color: PlayfulColors.orange,
                          onPressed: () {
                            if (_actual > 0) _ir(_actual - 1);
                          },
                        ),
                      ),
                      Expanded(
                        child: Center(
                          child: SceneText(
                            '${_actual + 1} de $total',
                            fontSize: 16,
                          ),
                        ),
                      ),
                      Opacity(
                        opacity: _actual < total - 1 ? 1 : 0.35,
                        child: RoundIconButton(
                          icon: Icons.arrow_forward_rounded,
                          tooltip: 'Siguiente',
                          color: PlayfulColors.orange,
                          onPressed: () {
                            if (_actual < total - 1) _ir(_actual + 1);
                          },
                        ),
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
}

class _Perfil extends StatefulWidget {
  const _Perfil({required this.pid});

  final String pid;

  @override
  State<_Perfil> createState() => _PerfilState();
}

class _PerfilState extends State<_Perfil> {
  Future<Copia?>? _datos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    _datos ??= CopiaLocal.traer(
      app,
      'perfil:${widget.pid}',
      () => app.client.rpc<dynamic>(
        'perfil_jugador',
        params: {'p_user': widget.pid},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Copia?>(
      future: _datos,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final datos = snap.data?.datos;
        // El servidor respondió pero no lo deja ver (es de la otra edad:
        // niños y mayores no se ven los perfiles).
        if (snap.data != null && !snap.data!.guardada && datos == null) {
          return const SinCopiaAviso(
            texto:
                'Este perfil no se puede ver: es de un jugador de otra edad.',
          );
        }
        if (datos is! Map) {
          return const SinCopiaAviso(
            texto:
                'Este perfil se descarga la primera vez que lo abres con '
                'conexión.',
          );
        }
        return _Contenido(
          pid: widget.pid,
          p: Map<String, dynamic>.from(datos),
          guardada: snap.data!.guardada,
        );
      },
    );
  }
}

class _Contenido extends StatelessWidget {
  const _Contenido({
    required this.pid,
    required this.p,
    required this.guardada,
  });

  final String pid;
  final Map<String, dynamic> p;
  final bool guardada;

  int _n(Object? v) => (v as num?)?.toInt() ?? 0;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final names = AppScope.of(context).config.economy;
    final accesorios = (p['accesorios'] as Map?)?.map(
      (k, v) => MapEntry('$k', '$v'),
    );
    final liga = Liga.dePerlas(_n(p['perlas']));
    final victorias = p['victorias'] is Map
        ? Map<String, dynamic>.from(p['victorias'] as Map)
        : const <String, dynamic>{};
    final derrotas = p['derrotas'] is Map
        ? Map<String, dynamic>.from(p['derrotas'] as Map)
        : null;
    // Donde más gana: el juego con más victorias (si no hay empate arriba).
    final orden = [...JuegoDesafio.values]
      ..sort((a, b) => _n(victorias[b.id]).compareTo(_n(victorias[a.id])));
    final favorito =
        _n(victorias[orden[0].id]) > 0 &&
            _n(victorias[orden[0].id]) > _n(victorias[orden[1].id])
        ? orden[0].nombre
        : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        if (guardada) ...[
          const CopiaGuardadaAviso(),
          const SizedBox(height: 10),
        ],
        // Espacio arriba: sombreros y coronas sobresalen de la cabeza.
        Padding(
          padding: const EdgeInsets.only(top: 56),
          child: Center(
            // Con su estante y sus tesoros a la vista.
            child: OvejitaEscena(
              characterId: (p['personaje'] as String?) ?? 'ovejita',
              mood: MascotMood.happy,
              accessories: accesorios ?? const {},
              size: 190,
              editable: p['es_yo'] == true,
            ),
          ),
        ),
        SceneText(
          p['es_yo'] == true ? '${p['nombre']} (tú)' : '${p['nombre']}',
          fontSize: 26,
        ),
        if (p['ovejita'] != null)
          SceneText(
            'Su ovejita: ${p['ovejita']}',
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        if (p['codigo'] is String) ...[
          const SizedBox(height: 10),
          _Codigo(codigo: p['codigo'] as String, e: e),
        ],
        if (p['rebano'] is Map) ...[
          const SizedBox(height: 10),
          _SuRebano(datos: Map<String, dynamic>.from(p['rebano'] as Map), e: e),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: e.tarjeta(),
          child: Row(
            children: [
              Expanded(
                child: _Dato(
                  titulo: names.steps,
                  valor: numeroCorto(_n(p['pasos'])),
                  e: e,
                ),
              ),
              // Su sello de nivel con el nombre (como en el inicio).
              Expanded(
                child: Row(
                  children: [
                    SelloNivel(nivel: _n(p['nivel']).clamp(1, 999), size: 40),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _Dato(
                        titulo: 'Nivel ${_n(p['nivel'])}',
                        valor: names.levelName(_n(p['nivel']).clamp(1, 999)),
                        e: e,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: e.tarjeta(destacar: true),
          child: Row(
            children: [
              Insignia(liga, size: 96),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p['liga'] == 'ninos'
                          ? GrupoLiga.corderitos.nombre
                          : GrupoLiga.valientes.nombre,
                      style: e.suave,
                    ),
                    Text(liga.nombre, style: e.nombre),
                    const SizedBox(height: 4),
                    PerlaCuenta(liga.perlas, size: 26, color: e.texto),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: e.tarjeta(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Desafíos ganados', style: e.nombre),
              const SizedBox(height: 8),
              _PorJuego(cuenta: victorias, e: e),
              if (favorito != null) ...[
                const SizedBox(height: 8),
                Text('Donde más gana: $favorito', style: e.suave),
              ],
              // Las derrotas solo las ve el mismo jugador.
              if (derrotas != null) ...[
                const SizedBox(height: 12),
                Text('Desafíos perdidos (solo los ves tú)', style: e.suave),
                const SizedBox(height: 4),
                _PorJuego(cuenta: derrotas, e: e),
              ],
              // Lectura de la Biblia (si es pública, o la propia).
              if (!guardada) ProgresoBiblia(pid: pid),
            ],
          ),
        ),
      ],
    );
  }
}

/// Código del jugador (#OVI-XXXX) para que lo busquen, con botón de copiar.
class _Codigo extends StatelessWidget {
  const _Codigo({required this.codigo, required this.e});

  final String codigo;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
      decoration: e.tarjeta(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Código de jugador', style: e.suave),
              Text(
                '#$codigo',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.5,
                  color: e.texto,
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 100,
            child: AppButton(
              label: 'Copiar',
              color: PlayfulColors.blue,
              compact: true,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: '#$codigo'));
                if (context.mounted) {
                  showGameToast(context, 'Código copiado: #$codigo');
                }
              },
            ),
          ),
        ],
      ),
    ),
  );
}

/// Cuenta por juego: la portada de cada juego, su nombre y el número.
class _PorJuego extends StatelessWidget {
  const _PorJuego({required this.cuenta, required this.e});

  final Map<String, dynamic> cuenta;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) => GrillaJuegos(
    juegos: JuegoDesafio.values,
    alto: 0.72,
    portada: (j) => PortadaJuego(
      juego: j,
      debajo: Text(
        numeroCorto((cuenta[j.id] as num?)?.toInt() ?? 0),
        maxLines: 1,
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: e.texto,
        ),
      ),
    ),
  );
}

/// El rebaño del jugador: sello y nombre; al tocarlo se abre su ficha.
class _SuRebano extends StatelessWidget {
  const _SuRebano({required this.datos, required this.e});

  final Map<String, dynamic> datos;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) {
    final rango = (datos['rango'] as num?)?.toInt() ?? 1;
    return GestureDetector(
      onTap: () => abrirRebano(context, (datos['id'] as num).toInt()),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        decoration: e.tarjeta(),
        child: Row(
          children: [
            SizedBox(
              width: 56,
              height: 56,
              child: GameImage('assets/rebanos/rango-$rango.png'),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Rebaño', style: e.suave),
                  Text(
                    '${datos['nombre']}',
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

class _Dato extends StatelessWidget {
  const _Dato({required this.titulo, required this.valor, required this.e});

  final String titulo;
  final String valor;
  final EstiloDesafio e;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(titulo, style: e.suave),
      Text(
        valor,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: e.texto,
        ),
      ),
    ],
  );
}
