import 'package:supabase_flutter/supabase_flutter.dart';

import 'player_profile.dart';

/// Lee y guarda el perfil del jugador. Las reglas RLS del servidor garantizan
/// que cada usuario solo acceda al suyo.
class ProfileRepository {
  ProfileRepository(this._client);

  final SupabaseClient _client;

  Future<PlayerProfile?> fetch(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    return row == null ? null : PlayerProfile.fromRow(row);
  }

  /// Crea el perfil. El rango de edad después solo se cambia con
  /// `ParentalControlService.changeAgeGroup` (pide el PIN si existe).
  Future<PlayerProfile> create(PlayerProfile profile) async {
    final row = await _client
        .from('profiles')
        .insert(profile.toRow())
        .select()
        .single();
    return PlayerProfile.fromRow(row);
  }

  /// Cambia lo que el jugador puede editar: su nombre y el color del ícono.
  Future<PlayerProfile> updateEditable({
    required String userId,
    String? displayName,
    String? avatarColor,
  }) async {
    final row = await _client
        .from('profiles')
        .update({'display_name': ?displayName, 'avatar_color': ?avatarColor})
        .eq('user_id', userId)
        .select()
        .single();
    return PlayerProfile.fromRow(row);
  }
}
