import 'dart:convert';

import 'character_definition.dart';
import '../resources/recursos.dart';

/// Carga la ficha de un personaje (del servidor o del teléfono).
class CharacterRepository {
  const CharacterRepository();

  Future<CharacterDefinition> load(String id) async {
    final raw = await Recursos.instance.texto(
      'assets/characters/$id/character.json',
    );
    return CharacterDefinition.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }
}
