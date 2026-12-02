import 'package:material_ui/material_ui.dart';

import '../../core/content/juegos_datos.dart';
import '../../core/ui/game_image.dart';
import '../../core/ui/numeros.dart';
import 'desafio_repository.dart';
import 'insignia.dart';

/// Nombre e ícono de cada dato (contenido: juegos.json, «marcador»; se
/// cambian sin compilar). Los íconos son dibujos del juego.
const _porDefecto = <String, (String, String)>{
  'aciertos': ('Aciertos', 'assets/juegos/premios/estrella.png'),
  'tiempo': ('Tiempo', 'assets/iconos/reloj.png'),
  'preguntas': ('Preguntas', 'assets/juegos/objetos/tablas.png'),
  'corazones': ('Corazones', 'assets/juegos/premios/corazon.png'),
  'espigas': ('Espigas', 'assets/juegos/premios/espigas.png'),
  'intentos': ('Intentos', 'assets/iconos/carta.png'),
  'parejas': ('Parejas', 'assets/iconos/carta.png'),
  'aguanto': ('Aguantó', 'assets/iconos/reloj.png'),
  'filas': ('Filas', 'assets/juegos/mundo/lab-pared.png'),
  'piezas': ('Piezas', 'assets/juegos/mundo/lab-jeroglifico.png'),
  'puntos': ('Puntos', 'assets/juegos/premios/estrella.png'),
  'piedras': ('Piedras', 'assets/juegos/honda/ovi-piedra.png'),
  'golpes': ('Golpes recibidos', 'assets/juegos/honda/goliat-roca.png'),
  'pedradas': ('Pedradas a Goliat', 'assets/juegos/objetos/honda.png'),
  'ovejas': ('Ovejas', 'assets/juegos/mundo/oveja-1.png'),
  'ultima': ('Última oveja', 'assets/iconos/reloj.png'),
  'promedio': ('Por oveja', 'assets/iconos/reloj.png'),
};

(String, String) _dato(String id) {
  final d = JuegosDatos.mapa('marcador')[id];
  final base = _porDefecto[id] ?? (id, 'assets/iconos/reloj.png');
  if (d is Map) {
    return (
      (d['nombre'] as String?) ?? base.$1,
      (d['icono'] as String?) ?? base.$2,
    );
  }
  return base;
}

/// Por qué ganó el que ganó, en pocas palabras: «menos piedras».
String motivoDe(String id, JuegoDesafio juego) => switch (id) {
  'aciertos' => 'más aciertos',
  'tiempo' => juego.esMinijuego ? 'más rápido' : 'respondió más rápido',
  'corazones' => 'más corazones',
  'espigas' => 'más espigas',
  'intentos' => 'menos intentos',
  'aguanto' => 'aguantó más',
  'filas' => 'más filas',
  'piezas' => 'más piezas',
  'puntos' => 'más puntos',
  'piedras' => 'menos piedras',
  'golpes' => 'menos golpes recibidos',
  'ovejas' => 'más ovejas',
  'ultima' => 'juntó la última antes',
  _ => 'marca no válida',
};

String _valor(FilaMarcador f, int v) =>
    f.esTiempo ? MarcaVista.tiempoTexto(v) : numeroCorto(v);

/// Desglose del desafío: los datos de los dos, con dibujo, y resaltado el
/// que decidió. Cada texto en una sola línea (se achica si no entra).
class MarcadorTarjeta extends StatelessWidget {
  const MarcadorTarjeta({
    super.key,
    required this.marcador,
    required this.otroNombre,
  });

  final Marcador marcador;
  final String otroNombre;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final suave = e.suave.copyWith(fontWeight: FontWeight.w700);
    Widget celda(String texto, TextStyle estilo) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(texto, maxLines: 1, style: estilo),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
      decoration: e.tarjeta(),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                const SizedBox(width: 38),
                const Expanded(flex: 5, child: SizedBox.shrink()),
                Expanded(flex: 3, child: celda('Tú', suave)),
                Expanded(flex: 3, child: celda(otroNombre, suave)),
              ],
            ),
          ),
          const SizedBox(height: 6),
          for (final f in marcador.filas)
            _Fila(f: f, decide: f.id == marcador.decidio),
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.f, required this.decide});

  final FilaMarcador f;
  final bool decide;

  @override
  Widget build(BuildContext context) {
    final e = EstiloDesafio.de(context);
    final (nombre, icono) = _dato(f.id);
    TextStyle numero(bool mejor) => TextStyle(
      fontSize: 18,
      fontWeight: mejor ? FontWeight.w900 : FontWeight.w600,
      color: mejor ? e.acento : e.texto,
    );
    Widget valor(int v, bool mejor) => Container(
      margin: const EdgeInsets.symmetric(horizontal: 3),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: mejor
          ? BoxDecoration(
              color: e.acento.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            )
          : null,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(_valor(f, v), maxLines: 1, style: numero(mejor)),
      ),
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: decide
          ? BoxDecoration(
              color: e.destacada,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: e.acento, width: 2),
            )
          : null,
      child: Row(
        children: [
          SizedBox(width: 30, height: 30, child: GameImage(icono)),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                nombre,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: e.texto,
                ),
              ),
            ),
          ),
          Expanded(flex: 3, child: valor(f.yo, f.mejor == 'yo')),
          Expanded(flex: 3, child: valor(f.otro, f.mejor == 'otro')),
        ],
      ),
    );
  }
}
