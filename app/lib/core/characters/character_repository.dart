import 'dart:convert';

import 'package:flutter/services.dart';

import 'character_definition.dart';

/// Carga la ficha de un personaje desde sus assets.
class CharacterRepository {
  const CharacterRepository();

  Future<CharacterDefinition> load(String id) async {
    final raw = await rootBundle.loadString(
      'assets/characters/$id/character.json',
    );
    return CharacterDefinition.fromJson(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }
}
