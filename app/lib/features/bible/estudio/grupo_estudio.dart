import 'package:material_ui/material_ui.dart';

import 'estilo_biblia.dart';
import 'marca.dart';
import '../../../core/interfaz/interfaz.dart';

/// Las marcas de un mismo capítulo (para agrupar «Mi estudio»).
class GrupoMarcas {
  GrupoMarcas(this.libro, this.capitulo);

  final String libro;
  final int capitulo;
  final marcas = <MarcaBiblia>[];
}

/// Un capítulo de «Mi estudio»: «Juan 3 (4)» y, al abrirlo, sus versículos.
class GrupoEstudio extends StatelessWidget {
  const GrupoEstudio({
    super.key,
    required this.titulo,
    required this.cantidad,
    required this.abierto,
    required this.e,
    required this.hijos,
  });

  final String titulo;
  final int cantidad;
  final bool abierto;
  final EstiloBiblia e;
  final List<Widget> hijos;

  /// Agrupa una lista ya ordenada por libro y capítulo.
  static List<GrupoMarcas> armar(List<MarcaBiblia> ordenadas) {
    final grupos = <GrupoMarcas>[];
    for (final m in ordenadas) {
      final ultimo = grupos.isEmpty ? null : grupos.last;
      if (ultimo == null ||
          ultimo.libro != m.libro ||
          ultimo.capitulo != m.capitulo) {
        grupos.add(GrupoMarcas(m.libro, m.capitulo)..marcas.add(m));
      } else {
        ultimo.marcas.add(m);
      }
    }
    return grupos;
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    decoration: e.tarjeta(),
    child: Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        initiallyExpanded: abierto,
        title: Text(titulo, style: e.titulo),
        subtitle: Text(
          cantidad == 1
              ? Interfaz.t('estudio.grupo_estudio.1_marca', '1 marca')
              : Interfaz.f('estudio.grupo_estudio.marcas', '{1} marcas', [
                  cantidad,
                ]),
          style: e.suave,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        children: hijos,
      ),
    ),
  );
}
