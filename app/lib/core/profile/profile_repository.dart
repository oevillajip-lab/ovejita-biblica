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

  Future<PlayerProfile> save(PlayerProfile profile) async {
    final row = await _client
        .from('profiles')
        .upsert(profile.toRow())
        .select()
        .single();
    return PlayerProfile.fromRow(row);
  }
}
