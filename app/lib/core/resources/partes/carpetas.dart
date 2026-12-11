// Recursos: carpetas armadas (los archivos de un grupo con sus nombres de
// verdad, para lo que se abre como página, como los juegos web).
part of '../recursos.dart';

extension RecursosCarpetas on Recursos {
  Directory? get _raizCarpetas {
    final dir = _dir;
    return dir == null ? null : Directory('${dir.parent.path}/carpetas');
  }

  /// Deja en una carpeta del teléfono los archivos del grupo [grupo] (cada
  /// uno sin el prefijo [base]) y los [extras] de la app (en `app/<ruta>`), y
  /// devuelve la ruta de la carpeta. Lo que falta se baja (la primera vez);
  /// después todo queda guardado y se juega sin conexión (si hay una versión
  /// nueva que no se pudo bajar, sigue la de antes). Si el grupo se quita del
  /// servidor, la carpeta se borra sola. null si el juego nunca se bajó.
  Future<String?> armarCarpeta(
    String grupo, {
    required String base,
    List<String> extras = const [],
    void Function(double avance)? alAvanzar,
    bool esperar = false,
  }) async {
    final raiz = _raizCarpetas;
    final propias = clavesDe(grupo);
    if (raiz == null || propias.isEmpty) return null;
    // Que la cola de descargas lo tenga en cuenta (y lo mantenga al día).
    desbloquear([grupo]);
    final claves = [...propias, ...extras];
    final carpeta = '${raiz.path}/$grupo';
    try {
      var hechos = 0;
      for (final clave in claves) {
        final relativa = clave.startsWith(base)
            ? clave.substring(base.length)
            : 'app/$clave';
        final destino = File('$carpeta/$relativa');
        // Para abrir el juego ya: la copia que haya en el teléfono, y la
        // versión nueva baja por detrás (se verá la próxima vez). Con
        // [esperar] (preparar por detrás) se espera la nueva.
        final ya = esperar ? _listos[clave] : _copia(clave);
        if (ya != null && !_listos.containsKey(clave)) {
          unawaited(obtener(clave));
        }
        final origen = ya ?? await obtener(clave) ?? _copia(clave);
        if (origen == null) {
          // Sin conexión (o se cortó) y la versión nueva no está bajada: se
          // juega con la que ya estaba en la carpeta. Sin la página del
          // juego no se puede; un dibujo que nunca se bajó solo no se ve.
          if (relativa == 'index.html' && !destino.existsSync()) return null;
          alAvanzar?.call(++hechos / claves.length);
          continue;
        }
        if (!destino.existsSync() ||
            destino.lengthSync() != origen.lengthSync()) {
          await destino.parent.create(recursive: true);
          // Copia aparte y después se cambia de nombre: si el juego se
          // abre mientras se prepara por detrás, nunca ve un archivo a medias.
          final aparte = File(
            '${destino.path}.${DateTime.now().microsecondsSinceEpoch}',
          );
          await origen.copy(aparte.path);
          await aparte.rename(destino.path);
        }
        alAvanzar?.call(++hechos / claves.length);
      }
      return carpeta;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'recursos.armar_carpeta');
      return null;
    }
  }

  /// Borra las carpetas armadas de grupos que el servidor ya no tiene (un
  /// juego web quitado no ocupa lugar). Solo con la lista nueva del
  /// servidor en la mano.
  Future<void> _limpiarCarpetas() async {
    final raiz = _raizCarpetas;
    if (raiz == null || !raiz.existsSync()) return;
    await for (final e in raiz.list()) {
      final grupo = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (e is Directory && clavesDe(grupo).isEmpty) {
        try {
          await e.delete(recursive: true);
        } catch (fallo, pila) {
          Errores.anotar(fallo, pila, 'recursos.limpiar_carpetas');
        }
      }
    }
  }
}
