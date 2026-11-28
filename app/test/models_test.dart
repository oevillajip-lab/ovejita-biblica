import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/core/auth/auth_service.dart';
import 'package:ovejita_biblica/core/mascot/mascot.dart';
import 'package:ovejita_biblica/core/profile/age_group.dart';
import 'package:ovejita_biblica/core/profile/player_profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('la mascota se lee de la base y no envía el hambre al crearse', () {
    final mascot = Mascot.fromRow({
      'user_id': 'u1',
      'character_id': 'ovejita',
      'name': 'Copito',
      'skin_tone': 'tono_4',
      'equipped_accessories': {'head': 'gorro_lana'},
      'hunger': 30,
    });
    expect(mascot.equippedAccessories['head'], 'gorro_lana');
    expect(mascot.hunger, 30);
    expect(mascot.toInsertRow().containsKey('hunger'), isFalse);
  });

  test('el perfil guarda el rango de edad con el valor de la base', () {
    const profile = PlayerProfile(userId: 'u1', ageGroup: AgeGroup.teens12to17);
    expect(profile.toRow()['age_group'], 'teens_12_17');
    expect(PlayerProfile.fromRow(profile.toRow()).ageGroup, AgeGroup.teens12to17);
  });

  test('los errores de acceso se muestran en español', () {
    expect(
      friendlyAuthError(const AuthException('Invalid login credentials')),
      'El correo o la contraseña no son correctos.',
    );
  });
}
