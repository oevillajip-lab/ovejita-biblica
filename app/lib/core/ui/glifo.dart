import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'game_image.dart';

/// Íconos del juego. Nunca se usan los íconos genéricos del sistema: cada
/// uno es un dibujo de Ovi (contenido/recursos/assets: se cambia sin
/// compilar) o un emoji a color.
enum Glifo {
  // Flechas (un mismo dibujo, girado).
  atras('assets/iconos/flecha.png', giro: math.pi),
  adelante('assets/iconos/flecha.png'),
  arriba('assets/iconos/flecha.png', giro: -math.pi / 2),
  abajo('assets/iconos/flecha.png', giro: math.pi / 2),
  anterior('assets/iconos/flecha.png', giro: math.pi),
  siguiente('assets/iconos/flecha.png'),
  jugar('assets/iconos/flecha.png'),

  // Dibujos del juego.
  reloj('assets/iconos/reloj.png'),
  candado('assets/iconos/candado.png'),
  listo('assets/iconos/visto.png'),
  cerrar('assets/iconos/cruz.png'),
  ajustes('assets/iconos/engranaje.png'),
  sobre('assets/iconos/sobre.png'),
  campana('assets/iconos/campana.png'),
  bandera('assets/juegos/mundo/bandera.png'),
  estrella('assets/juegos/premios/estrella.png'),
  estrellaApagada('assets/juegos/premios/estrella.png', apagado: true),
  corazon('assets/juegos/premios/corazon.png'),
  corazonVacio('assets/juegos/premios/corazon.png', apagado: true),
  trofeo('assets/juegos/premios/trofeo.png'),
  medalla('assets/juegos/premios/medalla.png'),
  regalo('assets/juegos/premios/regalo.png'),
  gota('assets/juegos/premios/gota.png'),
  espiga('assets/juegos/premios/espigas.png'),
  huellas('assets/juegos/premios/huella.png'),
  oveja('assets/juegos/mundo/oveja-1.png'),
  caja('assets/juegos/mundo/caja.png'),
  bloques('assets/juegos/mundo/lab-pared.png'),
  nube('assets/juegos/mundo/nube.png'),
  lampara('assets/juegos/objetos/lampara.png'),

  // Emojis (se ven siempre, también sin conexión y antes de descargar).
  sinConexion(null, emoji: '📡'),
  tocar(null, emoji: '👆'),
  deslizar(null, emoji: '👉'),
  biblia(null, emoji: '📖'),
  persona(null, emoji: '🧑'),
  amigos(null, emoji: '👫'),
  cuidado(null, emoji: '⚠️'),
  juegos(null, emoji: '🎮'),
  buscar(null, emoji: '🔍'),
  pregunta(null, emoji: '❓'),
  abrir(null, emoji: '↗️'),
  mapa(null, emoji: '🗺️'),
  lugar(null, emoji: '📍'),
  paisaje(null, emoji: '🏞️'),
  info(null, emoji: '💡'),
  casa(null, emoji: '🏠'),
  descargar(null, emoji: '📥'),
  ropa(null, emoji: '👕'),
  dado(null, emoji: '🎲'),
  brillo(null, emoji: '✨'),
  sol(null, emoji: '☀️'),
  sonido(null, emoji: '🔊'),
  musica(null, emoji: '🎵'),
  vibrar(null, emoji: '📳'),
  ver(null, emoji: '👁️'),
  ocultar(null, emoji: '🙈'),
  subir(null, emoji: '📈'),
  letraMas(null, texto: 'A+'),
  letraMenos(null, texto: 'A−'),
  vertical(null, emoji: '↕️'),
  horizontal(null, emoji: '↔️'),
  rapido(null, emoji: '💨'),
  escudo(null, emoji: '🛡️'),
  girar(null, emoji: '🔄'),
  comida(null, emoji: '🍎'),
  pin(null, emoji: '🔢'),
  historia(null, emoji: '🎬'),
  feliz(null, emoji: '😊'),
  salir(null, emoji: '🚪'),
  racha(null, emoji: '🔥'),
  web(null, emoji: '🌐'),
  terminos(null, emoji: '📜'),
  familia(null, emoji: '👨‍👩‍👧'),
  rompecabezas(null, emoji: '🧩'),
  borrar(null, emoji: '🗑️'),
  circulo(null, emoji: '⚪'),
  edad(null, emoji: '🎂'),
  problema(null, emoji: '🐞'),
  datos(null, emoji: '📊'),
  corazonRoto(null, emoji: '💔');

  const Glifo(
    this.imagen, {
    this.giro = 0,
    this.apagado = false,
    this.emoji,
    this.texto,
  });

  /// Dibujo del juego (o null si es un emoji o un texto).
  final String? imagen;

  /// Giro del dibujo (las flechas son un mismo dibujo).
  final double giro;

  /// Se muestra apagado (estrella o corazón que falta).
  final bool apagado;
  final String? emoji;

  /// Para lo que se entiende mejor escrito («A+»).
  final String? texto;
}

/// Un [Glifo] del tamaño pedido. [color] solo tiñe los que son texto
/// (los dibujos y los emojis ya traen sus colores). Sin glifo (null) queda
/// el espacio vacío, como un ícono sin dibujo.
class GlifoIcon extends StatelessWidget {
  const GlifoIcon(
    this.glifo, {
    super.key,
    this.size = 24,
    this.color,
    this.semanticLabel,
  });

  final Glifo? glifo;
  final double size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final g = glifo;
    if (g == null) return SizedBox(width: size, height: size);
    final img = g.imagen;
    Widget hijo;
    if (img != null) {
      hijo = GameImage(img, semanticLabel: semanticLabel);
      if (g.giro != 0) {
        hijo = Transform.rotate(angle: g.giro, child: hijo);
      }
      if (g.apagado) hijo = Opacity(opacity: 0.28, child: hijo);
    } else {
      final texto = g.emoji ?? g.texto ?? '';
      hijo = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          texto,
          semanticsLabel: semanticLabel,
          maxLines: 1,
          style: TextStyle(
            fontSize: size * 0.82,
            height: 1,
            fontWeight: FontWeight.w900,
            color: g.emoji == null ? (color ?? const Color(0xFF5D4037)) : null,
          ),
        ),
      );
    }
    return SizedBox(
      width: size,
      height: size,
      child: Center(child: hijo),
    );
  }
}
