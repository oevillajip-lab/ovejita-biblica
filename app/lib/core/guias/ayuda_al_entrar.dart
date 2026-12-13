import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../features/desafio/insignia.dart';
import '../../features/mascot/mascot_avatar.dart';
import '../app_scope.dart';
import '../app_state.dart';
import '../mascot/mascot_mood.dart';
import '../theme/app_style.dart';
import '../ui/app_button.dart';
import '../ui/economy_icons.dart';
import '../ui/game_image.dart';
import '../servidor/eventos.dart';
import '../destinos/destinos.dart';
import 'guias.dart';
import '../ui/boton_leer.dart';
import '../../features/mascot/ovejas_corriendo.dart';
import 'boton_ayuda.dart';
import '../interfaz/boton_servidor.dart';
import '../interfaz/interfaz.dart';

/// La primera vez que se entra a un lugar, muestra su ayuda (una sola
/// ventanita). [clave] es el lugar en guias.json («armario», «juego:honda»…).
///
/// Además deja el botón «?» de esa ayuda: en la barra de arriba
/// ([GameTopBar]) o, si la pantalla no la tiene, flotando arriba a la
/// derecha ([flotante]).
class AyudaAlEntrar extends StatefulWidget {
  const AyudaAlEntrar({
    super.key,
    required this.clave,
    required this.child,
    this.flotante = false,
    this.arriba = 8,
  });

  final String? clave;
  final Widget child;

  /// La pantalla no tiene barra de arriba: el «?» va flotando.
  final bool flotante;

  /// Distancia del «?» flotante al borde de arriba (debajo de la barra del
  /// teléfono).
  final double arriba;

  @override
  State<AyudaAlEntrar> createState() => _AyudaAlEntrarState();
}

class _AyudaAlEntrarState extends State<AyudaAlEntrar> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_quizas()));
  }

  Future<void> _quizas() async {
    final clave = widget.clave;
    if (clave == null || !mounted) return;
    final app = AppScope.maybeOf(context);
    final usuario = app?.auth.currentUser?.id;
    if (usuario == null) return;
    await Guias.cargar();
    final ayuda = Guias.ayuda(clave);
    if (ayuda != null &&
        mounted &&
        !await Guias.yaVista(usuario, clave, ayuda.version)) {
      await Guias.marcarVista(usuario, clave, ayuda.version);
      if (!mounted) return;
      await mostrarGuia(context, ayuda.pasos);
    }
    await _avisosDelLugar(clave);
  }

  /// Avisos que se ven una vez por sesión (los «cada vez»).
  static final _vistosEnSesion = <int>{};

  /// Avisos del servidor para este lugar: salen al entrar, después de la
  /// ayuda. Si traen regalo, se cobra en la ventana.
  Future<void> _avisosDelLugar(String clave) async {
    final ev = EventosServidor.instancia;
    final app = AppScope.maybeOf(context);
    if (app == null) return;
    for (final a in ev.anunciosDe(clave)) {
      if (!mounted || !_vistosEnSesion.add(a.id)) continue;
      var pasos = a.pasos;
      final guia = a.guia;
      if (pasos.isEmpty && guia != null) pasos = Guias.guia(guia) ?? const [];
      if (pasos.isEmpty) {
        pasos = [
          PasoGuia(
            titulo: a.titulo,
            texto: a.texto,
            textoNinos: null,
            imagenes: [?a.imagen],
            gesto: 'celebrating',
            version: 1,
          ),
        ];
      }
      final conRegalo = a.regalo != null && !a.cobrado;
      var cobrado = a.cobrado;
      final accion = await mostrarGuia(
        context,
        pasos,
        regalo: conRegalo,
        cobrar: () async {
          final r = await ev.cobrarRegalo(app.client, a.id);
          if (r == null) return null;
          if (r['ok'] == true || r['reason'] == 'ya_cobrado') cobrado = true;
          if (r['ok'] != true) {
            return Interfaz.t(
              'guias.ayuda_al_entrar.este_regalo_ya_no_esta_disponible',
              'Este regalo ya no está disponible.',
            );
          }
          app.applyTotals(r);
          return Interfaz.t(
            'guias.ayuda_al_entrar.listo_ya_tienes_tu_regalo',
            '¡Listo! Ya tienes tu regalo.',
          );
        },
      );
      if (!a.cadaVez && (a.regalo == null || cobrado)) {
        await ev.cerrarAnuncio(app.client, a.id);
      }
      // El botón del aviso lleva a cualquier lugar (donar, Biblia, rebaño…).
      if (accion != null && mounted) await Destinos.ir(accion);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clave = widget.clave;
    if (clave == null) return widget.child;
    return AyudaLugar(
      clave: clave,
      child: !widget.flotante
          ? widget.child
          : Stack(
              children: [
                widget.child,
                Positioned(
                  top: MediaQuery.paddingOf(context).top + widget.arriba,
                  right: 12,
                  child: BotonAyuda(clave: clave),
                ),
              ],
            ),
    );
  }
}

/// Ventanita de ayuda o guía: la ovejita, el título, la explicación y los
/// dibujos. Con una página, «¡Entendido!»; con varias, Siguiente, Anterior
/// y Saltar. Con el diseño de niños o de mayores.
///
/// Las ventanas del servidor pueden traer un [regalo] (se cobra en la última
/// página con [cobrar], que devuelve el mensaje para mostrar) y botones que
/// llevan a un lugar: entonces devuelve esa acción.
Future<String?> mostrarGuia(
  BuildContext context,
  List<PasoGuia> pasos, {
  bool regalo = false,
  Future<String?> Function()? cobrar,
}) {
  if (pasos.isEmpty) return Future.value();
  return showDialog<String>(
    context: context,
    barrierDismissible: !regalo,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
      child: _GuiaVentana(pasos: pasos, regalo: regalo, cobrar: cobrar),
    ),
  );
}

class _GuiaVentana extends StatefulWidget {
  const _GuiaVentana({required this.pasos, this.regalo = false, this.cobrar});

  final List<PasoGuia> pasos;
  final bool regalo;
  final Future<String?> Function()? cobrar;

  @override
  State<_GuiaVentana> createState() => _GuiaVentanaState();
}

class _GuiaVentanaState extends State<_GuiaVentana> {
  int _i = 0;

  /// Mensaje del regalo ya cobrado (o del intento fallido).
  String? _mensaje;
  bool _cobrando = false;

  Future<void> _recibir() async {
    final cobrar = widget.cobrar;
    if (cobrar == null || _cobrando) return;
    setState(() => _cobrando = true);
    final m = await cobrar();
    if (!mounted) return;
    setState(() {
      _cobrando = false;
      _mensaje =
          m ??
          Interfaz.t(
            'guias.ayuda_al_entrar.no_se_pudo_recibir_el_regalo',
            'No se pudo recibir el regalo. Revisa tu conexión.',
          );
    });
  }

  /// El botón principal de la página: el de la página (con su acción), el
  /// del regalo en la última, o Siguiente / ¡Listo!.
  Widget _botonPrincipal(
    PasoGuia paso, {
    required bool ultimo,
    required int n,
  }) {
    if (ultimo && widget.regalo && _mensaje == null) {
      return AppButton(
        id: 'guias.ayuda_al_entrar.boton',
        label: _cobrando
            ? 'Recibiendo…'
            : Interfaz.t(
                'guias.ayuda_al_entrar.recibir_regalo',
                '¡Recibir regalo!',
              ),
        color: PlayfulColors.green,
        compact: n > 1,
        onPressed: _cobrando ? null : _recibir,
      );
    }
    final accion = paso.accion;
    return AppButton(
      id: 'guias.ayuda_al_entrar.boton_2',
      label:
          paso.boton ??
          (n == 1
              ? Interfaz.t('guias.ayuda_al_entrar.entendido', '¡Entendido!')
              : (ultimo
                    ? Interfaz.t('guias.ayuda_al_entrar.listo', '¡Listo!')
                    : Interfaz.t(
                        'guias.ayuda_al_entrar.siguiente',
                        'Siguiente',
                      ))),
      color: n == 1 ? PlayfulColors.green : PlayfulColors.yellow,
      compact: n > 1,
      onPressed: () {
        if (accion != null) {
          Navigator.of(context).pop(accion);
        } else if (ultimo) {
          Navigator.of(context).pop();
        } else {
          setState(() => _i++);
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final n = widget.pasos.length;
    final ultimo = _i == n - 1;
    final paso = widget.pasos[_i];
    final mensaje = ultimo ? _mensaje : null;
    // Centrada en la pantalla: la tarjeta con su alto natural. Si el texto
    // es corto y sobra lugar, abajo corren ovejas de los juegos (la ovejita
    // del jugador ya está arriba, en la tarjeta).
    final corto =
        paso.textoPara(ninos: e.ninos).length + paso.titulo.length < 260;
    return LayoutBuilder(
      builder: (context, box) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: box.maxHeight * 0.85),
            child: SingleChildScrollView(
              child: _tarjeta(e, paso, n, ultimo, mensaje),
            ),
          ),
          if (corto && box.maxHeight > 560)
            const SizedBox(height: 96, child: OvejasCorriendo()),
        ],
      ),
    );
  }

  Widget _tarjeta(
    EstiloDesafio e,
    PasoGuia paso,
    int n,
    bool ultimo,
    String? mensaje,
  ) {
    return VistaPasoGuia(
      paso: paso,
      pie: Column(
        children: [
          if (mensaje != null) ...[
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w900,
                fontSize: 16,
                color: e.texto,
              ),
            ),
            const SizedBox(height: 10),
          ],
          if (n > 1) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var j = 0; j < n; j++)
                  Container(
                    margin: const EdgeInsets.all(3),
                    width: j == _i ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: j == _i ? e.acento : e.borde,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Visibility.maintain(
                    visible: _i > 0,
                    child: AppButton(
                      id: 'guias.ayuda_al_entrar.anterior',
                      label: Interfaz.t(
                        'guias.ayuda_al_entrar.anterior_2',
                        'Anterior',
                      ),
                      color: Colors.white,
                      compact: true,
                      onPressed: () => setState(() => _i--),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _botonPrincipal(paso, ultimo: ultimo, n: n),
                ),
              ],
            ),
            if (!ultimo)
              BotonServidor(
                id: 'guias.ayuda_al_entrar.saltar',
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    Interfaz.t('guias.ayuda_al_entrar.saltar_2', 'Saltar'),
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: e.texto,
                    ),
                  ),
                ),
              ),
          ] else
            _botonPrincipal(paso, ultimo: true, n: 1),
        ],
      ),
    );
  }
}

/// Un paso de guía dibujado (lo usan la ventanita y la guía completa).
class VistaPasoGuia extends StatelessWidget {
  const VistaPasoGuia({super.key, required this.paso, this.pie});

  final PasoGuia paso;
  final Widget? pie;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final mascot = AppScope.maybeOf(context)?.mascot;
    final gesto =
        MascotMood.values.where((m) => m.name == paso.gesto).firstOrNull ??
        MascotMood.happy;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: e.tarjeta(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mascot != null)
            MascotAvatar(
              characterId: mascot.characterId,
              mood: gesto,
              accessories: mascot.equippedAccessories,
              size: 84,
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  paso.titulo,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: e.ninos ? 22 : 19,
                    fontWeight: FontWeight.w800,
                    color: e.texto,
                  ),
                ),
              ),
              // Escuchar la ayuda (para los que todavía no leen).
              BotonLeer(
                texto: '${paso.titulo}. ${paso.textoPara(ninos: e.ninos)}',
                tamano: 24,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            paso.textoPara(ninos: e.ninos),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, height: 1.4, color: e.texto),
          ),
          if (paso.imagenes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                for (final i in paso.imagenes)
                  SizedBox(width: 52, height: 52, child: _dibujo(i)),
              ],
            ),
          ],
          if (pie != null) ...[const SizedBox(height: 16), pie!],
        ],
      ),
    );
  }

  /// Dibujos del contenido, o los que hace el juego («icono:espiga»…).
  static Widget _dibujo(String ruta) => switch (ruta) {
    'icono:espiga' => const EspigaIcon(size: 52),
    'icono:talento' => const TalentoIcon(size: 52),
    'icono:lampara' => const LamparaIcon(size: 52),
    _ => GameImage(ruta),
  };
}
