import 'age_group.dart';

/// Perfil del jugador (tabla `profiles`).
class PlayerProfile {
  const PlayerProfile({
    required this.userId,
    required this.ageGroup,
    this.displayName,
    this.avatarColor = 'celeste',
    this.cumpleDia,
    this.cumpleMes,
    this.nombreCambios = 0,
  });

  final String userId;
  final AgeGroup ageGroup;
  final String? displayName;

  /// Cumpleaños (solo día y mes; null si todavía no lo cargó).
  final int? cumpleDia;
  final int? cumpleMes;

  /// Cuántas veces cambió su nombre (se puede una sola vez).
  final int nombreCambios;

  /// El nombre ya no se puede cambiar (el único cambio ya se usó).
  bool get nombreFijo => nombreCambios >= 1;

  bool get tieneCumple => cumpleDia != null && cumpleMes != null;

  /// Color de fondo del ícono del jugador.
  final String avatarColor;

  factory PlayerProfile.fromRow(Map<String, dynamic> row) {
    return PlayerProfile(
      userId: row['user_id'] as String,
      ageGroup: AgeGroup.fromDb(row['age_group'] as String),
      displayName: row['display_name'] as String?,
      avatarColor: row['avatar_color'] as String? ?? 'celeste',
      cumpleDia: (row['cumple_dia'] as num?)?.toInt(),
      cumpleMes: (row['cumple_mes'] as num?)?.toInt(),
      nombreCambios: (row['nombre_cambios'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toRow() => {
    'user_id': userId,
    'age_group': ageGroup.dbValue,
    'display_name': displayName,
    'avatar_color': avatarColor,
    'cumple_dia': cumpleDia,
    'cumple_mes': cumpleMes,
    // nombre_cambios no se manda: lo lleva el servidor.
  };
}
