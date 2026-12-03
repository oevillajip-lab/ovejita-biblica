import '../../../core/errores/errores.dart';
import '../bible_repository.dart';
import '../buscador/buscador_biblia.dart';
import 'marca.dart';

/// El buscador de «Mi estudio»: busca en lo escrito de cada marca (el
/// texto del versículo, la nota y la cita), con las mismas reglas que el
/// buscador de la Biblia: sin tildes, plurales y conjugaciones, sinónimos
/// y citas como «Deuteronomio 5:7».
abstract final class BuscarEstudio {
  /// Las palabras de lo escrito en el buscador.
  static List<String> consulta(String texto) =>
      BuscadorBiblia.palabrasDe(texto.trim());

  /// Las palabras de una marca: libro, capítulo, versículo, texto y nota.
  static List<String> palabrasDe({
    required String libro,
    required int capitulo,
    required int versiculo,
    required String texto,
    required String nota,
  }) => BuscadorBiblia.palabrasDe('$libro $capitulo $versiculo $texto $nota');

  /// ¿Están todas las palabras de [consulta] en [palabras]? Las que
  /// coinciden se agregan a [resaltar] (para marcarlas en el texto).
  static bool coincide(
    List<String> consulta,
    List<String> palabras, {
    Map<String, List<String>> sinonimos = const {},
    Set<String>? resaltar,
  }) {
    for (final p in consulta) {
      final raiz = BuscadorBiblia.raiz(p);
      final sin = {...?sinonimos[p]};
      var esta = false;
      for (final t in palabras) {
        final igual =
            t == p ||
            // Escribiendo: «mandam» ya encuentra «mandamientos».
            (p.length >= 3 && t.startsWith(p)) ||
            (raiz.length >= 3 && BuscadorBiblia.raiz(t) == raiz) ||
            sin.contains(t);
        if (igual) {
          esta = true;
          resaltar?.add(t);
        }
      }
      if (!esta) return false;
    }
    return true;
  }

  /// El texto de cada marca en la versión de [repo] (un capítulo a la vez,
  /// del teléfono). Las marcas de capítulo entero llevan todo el capítulo.
  static Future<Map<String, String>> textos(
    BibleRepository repo,
    List<MarcaBiblia> marcas,
  ) async {
    final textos = <String, String>{};
    final porCapitulo = <String, List<MarcaBiblia>>{};
    for (final m in marcas) {
      porCapitulo.putIfAbsent('${m.libro}:${m.capitulo}', () => []).add(m);
    }
    try {
      for (final grupo in porCapitulo.values) {
        final primera = grupo.first;
        final versos = await repo.chapter(primera.libro, primera.capitulo);
        for (final m in grupo) {
          textos[m.clave] = m.esCapitulo
              ? versos.map((v) => v.text).join(' ')
              : versos
                        .where((v) => v.number == m.versiculo)
                        .firstOrNull
                        ?.text ??
                    '';
        }
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'estudio.textos');
    }
    return textos;
  }
}
