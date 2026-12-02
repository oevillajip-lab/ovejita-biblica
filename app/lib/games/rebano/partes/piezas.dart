// Junta tu rebaño: ovejas, premios y estados.
part of '../rebano_game.dart';

enum _Estado { entrando, libre, juntada, corral }

class _Oveja {
  _Oveja(this.pos, this.color, this.destino);
  Offset pos;
  final String color; // '', 'crema', 'gris'
  Offset destino; // a dónde corre al entrar
  _Estado estado = _Estado.entrando;
  double cara = 1;
  int lugar = 0; // puesto en la fila
  double pausa = 0; // se queda pastando un ratito
  double paseo = 0;
  Offset rumbo = Offset.zero;
  bool enLaPuerta = false; // ya pasó la entrada del corral
}

class _Premio {
  _Premio(this.tipo, this.pos, this.vida);
  final String tipo; // espiga, lampara
  final Offset pos;
  double vida, edad = 0;
}
