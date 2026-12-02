import 'package:supabase_flutter/supabase_flutter.dart';

import 'age_group.dart';

/// Resultado de una operación con el PIN de adulto.
class PinResult {
  const PinResult({
    required this.ok,
    this.reason,
    this.attemptsLeft,
    this.lockedUntil,
    this.libreDesde,
  });

  final bool ok;

  /// not_signed_in, invalid_format, already_set, wrong_pin, locked, login_required,
  /// pin_requerido, espera.
  final String? reason;
  final int? attemptsLeft;
  final DateTime? lockedUntil;

  /// Desde cuándo se puede volver a cambiar la edad (reason = espera).
  final DateTime? libreDesde;

  factory PinResult.fromJson(Map<String, dynamic> json) => PinResult(
    ok: json['ok'] == true,
    reason: json['reason'] as String?,
    attemptsLeft: json['attempts_left'] as int?,
    lockedUntil: json['locked_until'] == null
        ? null
        : DateTime.parse(json['locked_until'] as String),
    libreDesde: json['libre_desde'] == null
        ? null
        : DateTime.parse(json['libre_desde'] as String),
  );

  /// Mensaje claro para mostrar.
  String get message => switch (reason) {
    null => '',
    'wrong_pin' =>
      attemptsLeft == 0
          ? 'PIN incorrecto. Probaste demasiadas veces: espera 10 minutos.'
          : 'PIN incorrecto. Te quedan $attemptsLeft intentos.',
    'locked' => 'Demasiados intentos. Vuelve a probar en unos minutos.',
    'invalid_format' => 'El PIN tiene que ser de 4 números.',
    'already_set' => 'Ya hay un PIN creado.',
    'login_required' => 'Para crear un PIN nuevo, cierra sesión y vuelve a entrar. Tienes 10 minutos para hacerlo.',
    'pin_requerido' => 'Para cambiar la edad, primero un adulto tiene que crear un PIN en Ajustes.',
    'espera' => switch (libreDesde) {
      final DateTime d =>
        'La edad se cambió hace poco. Podrás cambiarla de nuevo el ${d.toLocal().day}/${d.toLocal().month}.',
      null => 'La edad se cambió hace poco. Vuelve a intentar en unos días.',
    },
    _ => 'Algo salió mal. Vuelve a intentar.',
  };
}

/// PIN de adulto. El PIN se guarda cifrado en el servidor y nunca llega al
/// teléfono: la app solo envía el PIN escrito y el servidor responde si es
/// correcto.
class ParentalControlService {
  ParentalControlService(this._client);

  final SupabaseClient _client;

  Future<bool> hasPin() async {
    final data =
        await _client.rpc('parental_pin_status') as Map<String, dynamic>;
    return data['has_pin'] == true;
  }

  Future<PinResult> createPin(String pin) async => PinResult.fromJson(
    await _client.rpc('set_parental_pin', params: {'new_pin': pin})
        as Map<String, dynamic>,
  );

  /// Cambia el rango de edad. Si hay PIN, hay que enviarlo.
  Future<PinResult> changeAgeGroup(AgeGroup group, {String? pin}) async =>
      PinResult.fromJson(
        await _client.rpc(
          'change_age_group',
          params: {'pin': pin, 'new_group': group.dbValue},
        ) as Map<String, dynamic>,
      );

  /// Crea un PIN nuevo si se olvidó (pide haber iniciado sesión hace poco).
  Future<PinResult> resetPin(String pin) async => PinResult.fromJson(
    await _client.rpc('reset_parental_pin', params: {'new_pin': pin})
        as Map<String, dynamic>,
  );
}
