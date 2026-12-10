import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/errores/errores.dart';
import '../../core/resources/recursos.dart';
import '../../core/theme/app_colors.dart';
import '../../core/ui/aviso_conexion.dart';
import '../../core/ui/diseno.dart';
import '../../core/ui/game_dialog.dart';
import 'bible_repository.dart';
import 'estudio/estilo_biblia.dart';
import '../../core/interfaz/interfaz.dart';
import '../../core/interfaz/boton_servidor.dart';

/// Elegir la versión de la Biblia. Devuelve el repositorio de la versión
/// nueva (ya probada: se pudo abrir), o null si no cambió.
///
/// Las marcas, notas y capítulos leídos valen para todas las versiones:
/// se guardan por libro, capítulo y versículo.
Future<BibleRepository?> elegirVersion(
  BuildContext context,
  BibleTranslation actual,
) async {
  VersionesBiblia versiones;
  try {
    versiones = await VersionesBiblia.cargar();
  } catch (fallo, pila) {
    Errores.anotar(fallo, pila, 'elegir_version.elegirVersion');
    versiones = VersionesBiblia.respaldo;
  }
  if (!context.mounted) return null;
  final elegida = await showModalBottomSheet<BibleTranslation>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _Lista(versiones: versiones.lista, actual: actual),
  );
  if (elegida == null || elegida.id == actual.id || !context.mounted) {
    return null;
  }
  final app = AppScope.of(context);
  final recursos = Recursos.instance;
  // Una versión que no viene en el juego se descarga entera al elegirla
  // (con internet) y desde ahí se lee sin conexión. Sin internet y sin
  // descargar, no se cambia.
  if (!elegida.bundled && !recursos.grupoListo(elegida.grupo)) {
    if (app.offline) {
      await showGameDialog(
        context,
        title: Interfaz.t(
          'bible.elegir_version.falta_descargarla',
          'Falta descargarla',
        ),
        message: Interfaz.f(
          'bible.elegir_version.se_descarga_una_sola_vez_con',
          '{1} se descarga una sola vez con internet. Conéctate y vuelve a elegirla; después se lee sin conexión.',
          [elegida.name],
        ),
      );
      return null;
    }
    final claves = recursos.clavesDe(elegida.grupo);
    if (claves.isEmpty || !await asegurarRecursos(context, claves: claves)) {
      return null;
    }
    if (!context.mounted) return null;
  }
  await app.preferences.setBibleVersion(elegida.id);
  // Así se baja entera para leer sin conexión.
  return BibleRepository.elegida(app.preferences);
}

class _Lista extends StatelessWidget {
  const _Lista({required this.versiones, required this.actual});

  final List<BibleTranslation> versiones;
  final BibleTranslation actual;

  @override
  Widget build(BuildContext context) {
    final e = EstiloBiblia.de(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
              child: Text(
                Interfaz.t(
                  'bible.elegir_version.version_de_la_biblia',
                  'Versión de la Biblia',
                ),
                style: e.titulo,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Text(
                Interfaz.t(
                  'bible.elegir_version.todas_son_libres_tus_marcas_notas',
                  'Todas son libres. Tus marcas, notas y capítulos leídos valen para cualquiera.',
                ),
                style: e.suave,
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  for (final t in versiones)
                    _Fila(
                      version: t,
                      elegida: t.id == actual.id,
                      e: e,
                      onTap: () => Navigator.pop(context, t),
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

/// Si la versión ya se puede leer sin conexión o cuánto pesa descargarla.
String _estado(BibleTranslation v) {
  final r = Recursos.instance;
  if (v.bundled || r.grupoListo(v.grupo)) {
    return Interfaz.t(
      'bible.elegir_version.lista_sin_conexion',
      'lista sin conexión',
    );
  }
  final mb = (r.bytesDe(v.grupo) / (1024 * 1024)).ceil();
  return Interfaz.f('bible.elegir_version.descargar_mb', 'descargar ({1} MB)', [
    mb,
  ]);
}

class _Fila extends StatelessWidget {
  const _Fila({
    required this.version,
    required this.elegida,
    required this.e,
    required this.onTap,
  });

  final BibleTranslation version;
  final bool elegida;
  final EstiloBiblia e;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: elegida ? Color.lerp(e.acento, Colors.white, 0.82) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(e.ninos ? 18 : 14),
        side: BorderSide(
          color: elegida ? e.acento : e.borde,
          width: elegida ? e.anchoBorde + 1 : e.anchoBorde,
        ),
      ),
      child: BotonServidor(
        id: 'bible.elegir_version.toque_toque',
        child: InkWell(
          borderRadius: BorderRadius.circular(e.ninos ? 18 : 14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Container(
                  width: 58,
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: elegida ? e.acento : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: e.borde, width: e.anchoBorde),
                  ),
                  child: TextoUnaLinea(
                    version.abbreviation,
                    estilo: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: elegida ? Diseno.textoSobre(e.acento) : e.texto,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextoUnaLinea(
                        version.name,
                        estilo: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: e.texto,
                        ),
                      ),
                      Text(
                        elegida
                            ? Interfaz.f(
                                'bible.elegir_version.la_que_estas_leyendo',
                                '{1} · la que estás leyendo',
                                [version.license],
                              )
                            : '${version.license} · ${_estado(version)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
