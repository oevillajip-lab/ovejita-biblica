import 'dart:async';

import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../errores/errores.dart';
import '../resources/recursos.dart';

/// La ovejita lee en voz alta: para los más chicos que todavía no leen.
///
/// Cómo suena se cambia desde el contenido, sin compilar
/// (assets/voz/voz.json): con la voz del teléfono (idioma, voz, velocidad y
/// tono) o con una voz real de un servicio (motor «servidor»: una dirección
/// que devuelve el audio del texto). Si el servicio falla, lee el teléfono.
///
/// Reglas: lee solo lo que se pidió, y se calla sola apenas se elige una
/// opción, cambia lo que hay en pantalla o se va a otra pantalla
/// ([VozAlNavegar]). Nunca sigue hablando de algo que ya no se ve.
class Voz {
  Voz._();

  static final instancia = Voz._();

  final _tts = FlutterTts();
  final _audio = AudioPlayer();
  bool _lista = false;

  /// Mascota del jugador ('ovejita', 'ovejito'...): cada una puede tener su
  /// voz (voz.json → por_personaje). La pone la app al cargar o cambiar.
  String? _personaje;
  set personaje(String? id) {
    if (id == _personaje) return;
    _personaje = id;
    _lista = false;
  }

  /// Lo de voz.json para la mascota actual (null: lo general).
  VozPersonaje? get _dePersonaje => _config.porPersonaje[_personaje];

  /// La configuración del contenido (la de siempre si no hay).
  VozConfig _config = const VozConfig();

  /// Quién está hablando ahora (el botón o la historia que lo pidió; null:
  /// nadie). Los botones lo miran para mostrar «parar».
  final hablando = ValueNotifier<Object?>(null);

  /// Las historias se narran solas (se apaga con el parlante tachado y queda
  /// guardado en el teléfono).
  final narrar = ValueNotifier<bool>(true);

  /// Cada lectura nueva o «callar» sube el turno: lo que quedaba de la
  /// anterior ya no se lee.
  int _turno = 0;

  static const _claveNarrar = 'voz_narrar';
  static const _claveVelocidad = 'voz_velocidad';
  static const _claveVozNombre = 'voz_nombre';

  /// Lo que eligió el jugador en Ajustes (null: lo del servidor).
  final velocidadJugador = ValueNotifier<double?>(null);
  final vozJugador = ValueNotifier<String?>(null);

  /// Velocidad con que lee ahora (la del jugador, salvo que el servidor la
  /// fuerce).
  double get velocidad {
    final base = _dePersonaje?.velocidad ?? _config.velocidad;
    return _config.forzar ? base : (velocidadJugador.value ?? base);
  }

  /// Android lee como mucho unos 4000 caracteres de una vez: lo largo (un
  /// capítulo) se lee en partes.
  static const _parte = 3000;

  Future<void> _preparar() async {
    if (_lista) return;
    _lista = true;
    try {
      final j = jsonDecode(
        await Recursos.instance.texto('assets/voz/voz.json'),
      );
      if (j is Map) _config = VozConfig.desdeJson(Map<String, dynamic>.from(j));
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.config');
    }
    try {
      final idiomas = await _tts.getLanguages;
      final lista = idiomas is List
          ? [for (final i in idiomas) '$i']
          : const <String>[];
      final idioma = _config.idiomas.where(lista.contains).firstOrNull;
      await _tts.setLanguage(idioma ?? _config.idiomas.first);
      final voz = await _elegirVoz(idioma ?? _config.idiomas.first);
      if (voz != null) await _tts.setVoice(voz);
      await _tts.setSpeechRate(velocidad);
      await _tts.setPitch(_dePersonaje?.tono ?? _config.tono);
      await _tts.awaitSpeakCompletion(true);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.preparar');
    }
  }

  /// La voz del teléfono que pide el contenido (por nombre) o, si no, la
  /// mejor del idioma (las de mejor calidad suenan menos a robot).
  Future<Map<String, String>?> _elegirVoz(String idioma) async {
    final voces = await _tts.getVoices;
    if (voces is! List) return null;
    final lista = [
      for (final v in voces)
        if (v is Map) {for (final e in v.entries) '${e.key}': '${e.value}'},
    ];
    Map<String, String>? elegida;
    final delJugador = _config.forzar ? null : vozJugador.value;
    if (delJugador != null) {
      elegida = lista.where((v) => v['name'] == delJugador).firstOrNull;
    }
    // La voz de la mascota: por nombre exacto o por su número en la lista
    // de Ajustes → Voz (el mismo orden: español, las mejores primero).
    final pj = _dePersonaje;
    if (elegida == null && pj?.nombre != null) {
      elegida = lista.where((v) => v['name'] == pj!.nombre).firstOrNull;
    }
    if (elegida == null && pj?.numero != null) {
      final orden = _ordenadas(lista);
      final i = pj!.numero! - 1;
      if (i >= 0 && i < orden.length) elegida = orden[i];
    }
    if (elegida == null && _config.vozNombre != null) {
      final nombre = _config.vozNombre;
      elegida = lista.where((v) => v['name'] == nombre).firstOrNull;
    }
    if (elegida == null && _config.mejorVoz) {
      final delIdioma =
          lista
              .where(
                (v) => (v['locale'] ?? '').startsWith(idioma.split('-').first),
              )
              .toList()
            ..sort((a, b) => _calidad(b).compareTo(_calidad(a)));
      elegida = delIdioma.firstOrNull;
    }
    return elegida == null
        ? null
        : {
            'name': elegida['name'] ?? '',
            'locale': elegida['locale'] ?? idioma,
          };
  }

  /// Las voces en español, las de mejor calidad primero (el orden de
  /// Ajustes → Voz).
  static List<Map<String, String>> _ordenadas(List<Map<String, String>> l) =>
      l.where((v) => (v['locale'] ?? '').startsWith('es')).toList()
        ..sort((a, b) => _calidad(b).compareTo(_calidad(a)));

  static int _calidad(Map<String, String> v) =>
      (int.tryParse(v['quality'] ?? '') ?? 0) +
      ((v['locale'] ?? '').startsWith('es-US') ||
              (v['locale'] ?? '').startsWith('es-419')
          ? 50
          : 0);

  /// Lee con el servicio del contenido; false si no hay o falló (entonces
  /// lee el teléfono).
  Future<bool> _leerConServicio(String texto, int turno) async {
    final plantilla = _config.urlServicio;
    if (_config.motor != 'servidor' || plantilla == null) return false;
    try {
      final url = plantilla
          .replaceAll('{texto}', Uri.encodeComponent(texto))
          .replaceAll(
            '{voz}',
            Uri.encodeComponent(
              _dePersonaje?.vozServicio ?? _config.vozServicio ?? '',
            ),
          );
      await _audio.stop();
      final fin = _audio.onPlayerComplete.first;
      await _audio.play(UrlSource(url));
      await Future.any([fin, _esperarCorte(turno)]);
      return true;
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.servicio');
      return false;
    }
  }

  /// Termina cuando alguien corta la lectura (cambia el turno).
  Future<void> _esperarCorte(int turno) async {
    while (turno == _turno) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  }

  /// Las voces en español que tiene el teléfono (para elegir en Ajustes),
  /// las de mejor calidad primero.
  Future<List<({String nombre, String idioma})>> voces() async {
    try {
      await _preparar();
      final voces = await _tts.getVoices;
      if (voces is! List) return const [];
      final lista = _ordenadas([
        for (final v in voces)
          if (v is Map) {for (final e in v.entries) '${e.key}': '${e.value}'},
      ]);
      return [
        for (final v in lista)
          (nombre: v['name'] ?? '', idioma: v['locale'] ?? ''),
      ];
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.voces');
      return const [];
    }
  }

  /// El servidor fija la voz y la velocidad (el jugador no las cambia).
  Future<bool> servidorFuerza() async {
    await _preparar();
    return _config.forzar;
  }

  /// Guarda la velocidad elegida (null: la del servidor) y la aplica.
  Future<void> cambiarVelocidad(double? v) async {
    velocidadJugador.value = v;
    try {
      final p = await SharedPreferences.getInstance();
      if (v == null) {
        await p.remove(_claveVelocidad);
      } else {
        await p.setDouble(_claveVelocidad, v);
      }
      await _tts.setSpeechRate(velocidad);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.velocidad');
    }
  }

  /// Guarda la voz elegida (null: la del servidor) y la aplica.
  Future<void> cambiarVoz(String? nombre) async {
    vozJugador.value = nombre;
    try {
      final p = await SharedPreferences.getInstance();
      if (nombre == null) {
        await p.remove(_claveVozNombre);
      } else {
        await p.setString(_claveVozNombre, nombre);
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.cambiarVoz');
    }
    // Se vuelve a preparar con la voz nueva en la próxima lectura.
    _lista = false;
  }

  /// Al abrir la app: si el jugador apagó la narración de las historias y
  /// la voz y velocidad que eligió.
  Future<void> iniciar() async {
    try {
      final p = await SharedPreferences.getInstance();
      narrar.value = p.getBool(_claveNarrar) ?? true;
      velocidadJugador.value = p.getDouble(_claveVelocidad);
      vozJugador.value = p.getString(_claveVozNombre);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.iniciar');
    }
  }

  /// Prende o apaga la narración de las historias.
  Future<void> cambiarNarrar(bool si) async {
    narrar.value = si;
    if (!si) await callar();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_claveNarrar, si);
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.narrar');
    }
  }

  /// Lee [texto] (corta lo que estaba leyendo). [duenio] es quién lo pide.
  /// Devuelve true si lo leyó entero (false si lo cortaron).
  Future<bool> leer(String texto, {Object? duenio}) async {
    final turno = ++_turno;
    hablando.value = duenio ?? texto;
    try {
      await _preparar();
      await _tts.stop();
      for (final parte in partes(texto)) {
        if (turno != _turno) return false;
        if (await _leerConServicio(parte, turno)) continue;
        await _tts.speak(parte);
      }
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.leer');
      return false;
    }
    if (turno != _turno) return false;
    hablando.value = null;
    return true;
  }

  /// Se calla ya (y no sigue con lo que quedaba).
  Future<void> callar() async {
    _turno++;
    hablando.value = null;
    try {
      await _tts.stop();
      await _audio.stop();
    } catch (fallo, pila) {
      Errores.anotar(fallo, pila, 'voz.callar');
    }
  }

  /// Si el que habla es [duenio], se calla (al desaparecer su botón).
  void callarSiEs(Object duenio) {
    if (hablando.value == duenio) unawaited(callar());
  }

  /// [texto] en partes que el teléfono puede leer de una vez, cortando en
  /// el final de una oración.
  static List<String> partes(String texto) {
    final limpio = texto.trim();
    if (limpio.length <= _parte) return limpio.isEmpty ? const [] : [limpio];
    final oraciones = limpio.split(RegExp(r'(?<=[.!?;:])\s+'));
    final partes = <String>[];
    final b = StringBuffer();
    for (final o in oraciones) {
      if (b.length + o.length + 1 > _parte && b.isNotEmpty) {
        partes.add(b.toString());
        b.clear();
      }
      // Una oración larguísima se corta igual (por palabras).
      var resto = o;
      while (resto.length > _parte) {
        final corte = resto.lastIndexOf(' ', _parte);
        final i = corte <= 0 ? _parte : corte;
        partes.add(resto.substring(0, i));
        resto = resto.substring(i).trimLeft();
      }
      if (b.isNotEmpty) b.write(' ');
      b.write(resto);
    }
    if (b.isNotEmpty) partes.add(b.toString());
    return partes;
  }
}

/// Cómo suena la voz (contenido: assets/voz/voz.json).
class VozConfig {
  const VozConfig({
    this.motor = 'telefono',
    this.idiomas = const ['es-419', 'es-US', 'es-ES', 'es-MX'],
    this.velocidad = 0.45,
    this.tono = 1.15,
    this.vozNombre,
    this.mejorVoz = true,
    this.urlServicio,
    this.vozServicio,
    this.forzar = false,
    this.porPersonaje = const {},
  });

  /// Voz de cada mascota ('ovejita', 'ovejito'...).
  final Map<String, VozPersonaje> porPersonaje;

  /// La voz y la velocidad del servidor ganan a lo que eligió el jugador.
  final bool forzar;

  /// 'telefono' (voz del teléfono) o 'servidor' (voz real de un servicio).
  final String motor;

  /// Idiomas a probar, en orden.
  final List<String> idiomas;
  final double velocidad;
  final double tono;

  /// Nombre exacto de una voz del teléfono (si no, la mejor del idioma).
  final String? vozNombre;

  /// Elegir sola la voz de mejor calidad del idioma.
  final bool mejorVoz;

  /// Dirección que devuelve el audio: {texto} y {voz} se reemplazan.
  final String? urlServicio;
  final String? vozServicio;

  factory VozConfig.desdeJson(Map<String, dynamic> j) {
    final tel = j['telefono'] is Map
        ? Map<String, dynamic>.from(j['telefono'] as Map)
        : const <String, dynamic>{};
    final srv = j['servidor'] is Map
        ? Map<String, dynamic>.from(j['servidor'] as Map)
        : const <String, dynamic>{};
    final idiomas = [
      for (final i in (tel['idiomas'] as List?) ?? const []) '$i',
    ];
    return VozConfig(
      motor: (j['motor'] as String?) ?? 'telefono',
      idiomas: idiomas.isEmpty ? const VozConfig().idiomas : idiomas,
      velocidad: ((tel['velocidad'] as num?) ?? 0.45).toDouble().clamp(
        0.1,
        1.0,
      ),
      tono: ((tel['tono'] as num?) ?? 1.15).toDouble().clamp(0.5, 2.0),
      vozNombre: tel['voz'] as String?,
      mejorVoz: tel['mejor_voz'] is bool ? tel['mejor_voz'] as bool : true,
      urlServicio: srv['url'] as String?,
      vozServicio: srv['voz'] as String?,
      forzar: tel['forzar'] == true,
      porPersonaje: {
        if (j['por_personaje'] case final Map m)
          for (final e in m.entries)
            if (e.value is Map)
              '${e.key}': VozPersonaje.desdeJson(
                Map<String, dynamic>.from(e.value as Map),
              ),
      },
    );
  }
}

/// La voz de una mascota: número en la lista de Ajustes → Voz (cambia según
/// el teléfono; si no hay tantas, se usa la general), nombre exacto, tono,
/// velocidad y la voz del servicio (motor «servidor»).
class VozPersonaje {
  const VozPersonaje({
    this.numero,
    this.nombre,
    this.tono,
    this.velocidad,
    this.vozServicio,
  });

  final int? numero;
  final String? nombre;
  final double? tono;
  final double? velocidad;
  final String? vozServicio;

  factory VozPersonaje.desdeJson(Map<String, dynamic> j) => VozPersonaje(
    numero: (j['voz'] as num?)?.toInt(),
    nombre: j['nombre'] is String && (j['nombre'] as String).isNotEmpty
        ? j['nombre'] as String
        : null,
    tono: (j['tono'] as num?)?.toDouble().clamp(0.5, 2.0),
    velocidad: (j['velocidad'] as num?)?.toDouble().clamp(0.1, 1.0),
    vozServicio: j['voz_servicio'] as String?,
  );
}

/// Se calla al ir a otra pantalla o volver (también al abrir una ventana).
class VozAlNavegar extends NavigatorObserver {
  void _callar() => unawaited(Voz.instancia.callar());

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _callar();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _callar();

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _callar();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _callar();
}
