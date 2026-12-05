import 'dart:convert';

import '../../../core/errores/errores.dart';
import '../../../core/resources/recursos.dart';
import '../bible_repository.dart';
import '../../../core/interfaz/interfaz.dart';

/// Un versículo encontrado.
class Encontrado {
  const Encontrado({
    required this.libro,
    required this.capitulo,
    required this.versiculo,
    required this.texto,
    required this.porSinonimo,
  });

  final BibleBook libro;
  final int capitulo;
  final int versiculo;
  final String texto;

  /// Apareció por un sinónimo (no por la palabra buscada).
  final bool porSinonimo;
}

/// Qué parte de la Biblia se busca.
enum Alcance { toda, antiguo, nuevo }

/// Resultado de una búsqueda.
class Busqueda {
  const Busqueda({
    required this.encontrados,
    this.aviso,
    this.palabras = const {},
  });

  final List<Encontrado> encontrados;

  /// «Escribe al menos 3 letras», «Es una palabra muy común…».
  final String? aviso;

  /// Formas (sin tildes) que se resaltan en el texto.
  final Set<String> palabras;
}

/// Busca palabras y frases en toda una versión de la Biblia, en el teléfono
/// (el texto ya está descargado): instantáneo y sin conexión.
class BuscadorBiblia {
  BuscadorBiblia._();

  /// Versículos de cada versión, ya preparados (una vez por versión).
  static final _indices = <String, Future<List<_Verso>>>{};
  static Future<Map<String, List<String>>>? _sinonimos;
  static Future<Set<String>>? _comunes;

  static const minimoLetras = 3;

  /// Sin tildes y en minúsculas.
  static String normal(String s) {
    const de = 'áàäâéèëêíìïîóòöôúùüûñ';
    const a = 'aaaaeeeeiiiioooouuuun';
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = de.indexOf(ch);
      b.write(i < 0 ? ch : a[i]);
    }
    return b.toString();
  }

  static final _palabra = RegExp(r'[\p{L}\p{N}]+', unicode: true);

  static List<String> palabrasDe(String s) => [
    for (final m in _palabra.allMatches(normal(s))) m.group(0)!,
  ];

  static const _sufijos = [
    'amente', 'mente', 'aciones', 'acion', 'adoras', 'adores', 'adora', //
    'ador', 'osos', 'osas', 'oso', 'osa', 'idades', 'idad', 'ieron', 'aron',
    'iendo', 'ando', 'abamos', 'aban', 'aba', 'amos', 'emos', 'imos', 'ados',
    'adas', 'ado', 'ada', 'idos', 'idas', 'ido', 'ida', 'ais', 'an', 'en',
    'ar', 'er', 'ir', 'es', 'os', 'as', 's', 'o', 'a', 'e',
  ];

  /// La raíz de una palabra (para «Similares»: plurales y conjugaciones).
  static String raiz(String w) {
    for (final s in _sufijos) {
      if (w.endsWith(s) && w.length - s.length >= 2) {
        return w.substring(0, w.length - s.length);
      }
    }
    return w;
  }

  static Future<List<_Verso>> _indice(BibleRepository repo) =>
      _indices[repo.translation.id] ??= () async {
        final versos = <_Verso>[];
        for (final b in await repo.books()) {
          for (var c = 1; c <= b.chapters; c++) {
            for (final v in await repo.chapter(b.id, c)) {
              versos.add(_Verso(b, c, v.number, v.text, palabrasDe(v.text)));
            }
          }
        }
        return versos;
      }();

  /// Los sinónimos del contenido (assets/biblia/sinonimos.json).
  static Future<Map<String, List<String>>> sinonimos() =>
      _sinonimos ??= _leerSinonimos();

  static Future<Map<String, List<String>>> _leerSinonimos() async {
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/biblia/sinonimos.json'),
      ) as Map;
      return {
        for (final e in j.entries)
          if (e.value is List)
            '${e.key}': [for (final s in e.value as List) '$s'],
      };
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'buscador.sinonimos');
      return const {};
    }
  }

  static Future<Set<String>> _leerComunes() async {
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/biblia/palabras_comunes.json'),
      ) as Map;
      return {for (final p in (j['palabras'] as List? ?? const [])) '$p'};
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'buscador.comunes');
      return const {};
    }
  }

  /// Busca [consulta] en la versión de [repo]. Una frase entre comillas se
  /// busca tal cual; varias palabras, todas en el mismo versículo.
  static Future<Busqueda> buscar(
    BibleRepository repo,
    String consulta, {
    bool similares = false,
    Alcance alcance = Alcance.toda,
  }) async {
    final texto = consulta.trim();
    final frase =
        texto.length > 2 && texto.startsWith('"') && texto.endsWith('"');
    final palabras = palabrasDe(texto);
    final letras = palabras.join().length;
    if (letras < minimoLetras) {
      return Busqueda(
        encontrados: [],
        aviso: Interfaz.t(
          'buscador.buscador_biblia.escribe_al_menos_3_letras',
          'Escribe al menos 3 letras.',
        ),
      );
    }
    final indice = await _indice(repo);
    bool dentro(_Verso v) => switch (alcance) {
      Alcance.toda => true,
      Alcance.antiguo => !v.libro.newTestament,
      Alcance.nuevo => v.libro.newTestament,
    };

    if (frase) {
      final f = ' ${palabras.join(' ')} ';
      return Busqueda(
        encontrados: [
          for (final v in indice)
            if (dentro(v) && ' ${v.palabras.join(' ')} '.contains(f))
              v.encontrado(false),
        ],
        palabras: palabras.toSet(),
      );
    }

    final comunes = await (_comunes ??= _leerComunes());
    final sinonimos = similares
        ? await (_sinonimos ??= _leerSinonimos())
        : const <String, List<String>>{};
    // Por cada palabra: sus formas válidas (exacta o por raíz) y sinónimos.
    final raices = [for (final p in palabras) raiz(p)];
    final sin = [
      for (final p in palabras)
        {for (final s in sinonimos[p] ?? const <String>[]) s},
    ];
    bool coincide(String token, int i) =>
        token == palabras[i] || (similares && raiz(token) == raices[i]);

    final encontrados = <Encontrado>[];
    final resaltar = <String>{};
    for (final v in indice) {
      if (!dentro(v)) continue;
      var todas = true;
      var porSinonimo = false;
      for (var i = 0; i < palabras.length; i++) {
        var esta = false;
        for (final t in v.palabras) {
          if (coincide(t, i)) {
            esta = true;
            resaltar.add(t);
          } else if (sin[i].contains(t)) {
            esta = true;
            porSinonimo = true;
            resaltar.add(t);
          }
        }
        if (!esta) {
          todas = false;
          break;
        }
      }
      if (todas) encontrados.add(v.encontrado(porSinonimo));
    }
    final soloComun = palabras.length == 1 && comunes.contains(palabras.first);
    return Busqueda(
      encontrados: encontrados,
      palabras: resaltar,
      aviso: soloComun
          ? Interfaz.t(
              'buscador.buscador_biblia.es_una_palabra_muy_comun_agrega',
              'Es una palabra muy común. Agrega otra palabra o busca una frase entre comillas, por ejemplo "no temas".',
            )
          : null,
    );
  }
}

class _Verso {
  const _Verso(
    this.libro,
    this.capitulo,
    this.versiculo,
    this.texto,
    this.palabras,
  );

  final BibleBook libro;
  final int capitulo;
  final int versiculo;
  final String texto;
  final List<String> palabras;

  Encontrado encontrado(bool porSinonimo) => Encontrado(
    libro: libro,
    capitulo: capitulo,
    versiculo: versiculo,
    texto: texto,
    porSinonimo: porSinonimo,
  );
}
