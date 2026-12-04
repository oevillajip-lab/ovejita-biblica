import 'dart:io';

/// Reloj que el jugador no puede adelantar: cuenta segundos desde que se
/// prendió el teléfono (/proc/uptime, incluye el tiempo apagada la
/// pantalla), no la hora del sistema. Si el teléfono no lo deja leer, solo
/// cuenta el tiempo con el juego abierto.
class RelojSeguro {
  RelojSeguro({double? Function()? leerArranque, int Function()? abierto})
    : _arranque = (leerArranque ?? _leerUptime)(),
      _segundosAbierto = abierto ?? _cronometro();

  /// Segundos desde el arranque del teléfono al abrir el juego (o null).
  final double? _arranque;
  final int Function() _segundosAbierto;

  static int Function() _cronometro() {
    final c = Stopwatch()..start();
    return () => c.elapsed.inSeconds;
  }

  static double? _leerUptime() {
    try {
      final texto = File('/proc/uptime').readAsStringSync();
      return double.tryParse(texto.split(' ').first);
    } on FileSystemException {
      // Sin permiso de lectura en este teléfono: queda solo el tiempo con
      // el juego abierto (nunca cuenta de más).
      return null;
    }
  }

  /// Segundos que pasaron con el juego abierto (no se adelanta).
  int get abierto => _segundosAbierto();

  /// Segundos desde que se prendió el teléfono, o null si no se sabe.
  int? get desdeArranque {
    final a = _arranque;
    return a == null ? null : a.floor() + abierto;
  }

  /// Cuánto pasó seguro desde [antes] (un valor de [desdeArranque]
  /// guardado). Si el teléfono se reinició en el medio, cuenta solo desde el
  /// reinicio. Nunca da más que el tiempo real.
  int pasoDesde(int? antes) {
    final ahora = desdeArranque;
    if (antes == null || ahora == null) return 0;
    return ahora >= antes ? ahora - antes : ahora;
  }
}

/// Las Lámparas que se ven en el teléfono. El servidor es quien manda: cada
/// respuesta suya pone la cuenta en cero. Entre medio (y sin conexión) se
/// recargan con [RelojSeguro], así cambiar la hora del teléfono no da
/// Lámparas.
class Lamparas {
  Lamparas({RelojSeguro? reloj, this.maximo = 5, this.recarga = 1800})
    : reloj = reloj ?? RelojSeguro();

  final RelojSeguro reloj;

  /// Máximo que se recarga solo (puede cambiarlo el servidor).
  int maximo;

  /// Segundos por Lámpara (puede cambiarlo el servidor).
  int recarga;

  int _base = 5;

  /// Segundos ya juntados hacia la próxima Lámpara, al momento [_ancla].
  int _avance = 0;

  /// [RelojSeguro.abierto] al último cambio.
  int _ancla = 0;

  int get _juntado => _avance + reloj.abierto - _ancla;

  /// Lámparas que hay ahora.
  int get cantidad {
    if (_base >= maximo) return _base;
    return (_base + _juntado ~/ recarga).clamp(0, maximo);
  }

  /// Segundos hasta la próxima, o null si están llenas.
  int? get proxima {
    if (cantidad >= maximo) return null;
    return recarga - _juntado % recarga;
  }

  /// Lo que dijo el servidor: [cantidad] y segundos que faltan para la
  /// próxima.
  void delServidor(int cantidad, int? faltan, {int? tope, int? segundos}) {
    if (tope != null && tope > 0) maximo = tope;
    if (segundos != null && segundos > 0) recarga = segundos;
    _base = cantidad;
    _avance = faltan == null ? 0 : (recarga - faltan).clamp(0, recarga);
    _ancla = reloj.abierto;
  }

  /// Gasta una (jugando sin conexión). Devuelve false si no había.
  bool gastar() {
    final hay = cantidad;
    if (hay < 1) return false;
    final juntado = _juntado;
    _avance = hay >= maximo ? 0 : juntado - (hay - _base) * recarga;
    _base = hay - 1;
    _ancla = reloj.abierto;
    return true;
  }

  /// Para guardar en el teléfono (cerrar el juego no las rellena).
  Map<String, dynamic> guardar() => {
    'base': _base,
    'avance': _juntado,
    'arranque': reloj.desdeArranque,
  };

  /// Lo guardado; solo suma el tiempo que el reloj seguro confirma.
  void restaurar(Object? guardado) {
    if (guardado is! Map) return;
    final base = (guardado['base'] as num?)?.toInt();
    final avance = (guardado['avance'] as num?)?.toInt();
    if (base == null || avance == null) return;
    _base = base.clamp(0, maximo);
    _avance =
        avance.clamp(0, recarga * maximo) +
        reloj.pasoDesde((guardado['arranque'] as num?)?.toInt());
    _ancla = reloj.abierto;
  }
}
