import 'package:supabase_flutter/supabase_flutter.dart';

import 'mascot.dart';

/// Lee, crea y edita la mascota del jugador.
class MascotRepository {
  MascotRepository(this._client);

  final SupabaseClient _client;

  Future<Mascot?> fetch(String userId) async {
    final row = await _client
        .from('mascots')
        .select()
        .eq('user_id', userId)
        .maybeSingle();
    return row == null ? null : Mascot.fromRow(row);
  }

  Future<Mascot> create(Mascot mascot) async {
    final row = await _client
        .from('mascots')
        .insert(mascot.toInsertRow())
        .select()
        .single();
    return Mascot.fromRow(row);
  }

  /// Cambia solo lo que el jugador puede editar: nombre, personaje
  /// (ovejita u ovejito) y accesorios.
  Future<Mascot> updateLook({
    required String userId,
    String? name,
    String? characterId,
    Map<String, String>? equippedAccessories,
  }) async {
    final changes = <String, dynamic>{
      'name': ?name,
      'character_id': ?characterId,
      'equipped_accessories': ?equippedAccessories,
    };
    final row = await _client
        .from('mascots')
        .update(changes)
        .eq('user_id', userId)
        .select()
        .single();
    return Mascot.fromRow(row);
  }
}
