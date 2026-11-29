import 'age_group.dart';

/// Perfil del jugador (tabla `profiles`).
class PlayerProfile {
  const PlayerProfile({
    required this.userId,
    required this.ageGroup,
    this.displayName,
    this.avatarColor = 'celeste',
  });

  final String userId;
  final AgeGroup ageGroup;
  final String? displayName;

  /// Color de fondo del ícono del jugador.
  final String avatarColor;

  factory PlayerProfile.fromRow(Map<String, dynamic> row) {
    return PlayerProfile(
      userId: row['user_id'] as String,
      ageGroup: AgeGroup.fromDb(row['age_group'] as String),
      displayName: row['display_name'] as String?,
      avatarColor: row['avatar_color'] as String? ?? 'celeste',
    );
  }

  Map<String, dynamic> toRow() => {
    'user_id': userId,
    'age_group': ageGroup.dbValue,
    'display_name': displayName,
    'avatar_color': avatarColor,
  };
}
