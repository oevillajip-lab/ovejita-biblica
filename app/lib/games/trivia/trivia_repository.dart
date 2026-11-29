import 'package:supabase_flutter/supabase_flutter.dart';

/// Una pregunta tal como llega del servidor: SIN la respuesta correcta.
class TriviaQuestion {
  const TriviaQuestion({
    required this.id,
    required this.question,
    required this.options,
    this.reference,
  });

  final int id;
  final String question;
  final List<String> options;
  final String? reference;

  factory TriviaQuestion.fromJson(Map<String, dynamic> json) => TriviaQuestion(
    id: (json['id'] as num).toInt(),
    question: json['question'] as String,
    options: (json['options'] as List).cast<String>(),
    reference: json['reference'] as String?,
  );
}

/// Resultado de responder: lo decide y lo calcula el servidor.
class TriviaAnswer {
  const TriviaAnswer({
    required this.correct,
    required this.correctIndex,
    required this.stepsAwarded,
    this.espigasAwarded = 0,
    this.streak = 0,
    this.totals = const {},
    this.explanation,
    this.reference,
  });

  final bool correct;
  final int correctIndex;

  /// Pasos (experiencia) ganados con esta respuesta.
  final int stepsAwarded;

  /// Espigas (comida) ganadas con esta respuesta.
  final int espigasAwarded;

  /// Aciertos seguidos.
  final int streak;

  /// Totales del jugador después de responder (`steps`, `espigas`, `talentos`).
  final Map<String, dynamic> totals;
  final String? explanation;
  final String? reference;

  factory TriviaAnswer.fromJson(Map<String, dynamic> json) => TriviaAnswer(
    correct: json['correct'] == true,
    correctIndex: (json['correct_index'] as num).toInt(),
    stepsAwarded: (json['steps_awarded'] as num?)?.toInt() ?? 0,
    espigasAwarded: (json['espigas_awarded'] as num?)?.toInt() ?? 0,
    streak: (json['streak'] as num?)?.toInt() ?? 0,
    totals: {
      for (final k in const ['steps', 'espigas', 'talentos'])
        if (json[k] != null) k: json[k],
    },
    explanation: json['explanation'] as String?,
    reference: json['reference'] as String?,
  );
}

/// Habla con las funciones `get_trivia_round` y `answer_trivia` del servidor.
/// La app nunca ve las respuestas antes de contestar ni puede darse Pasos.
class TriviaRepository {
  TriviaRepository(this._client);

  final SupabaseClient _client;

  /// Valor que se manda cuando se acabó el tiempo.
  static const timeoutChoice = -1;

  Future<List<TriviaQuestion>> fetchRound({int size = 5}) async {
    final data = await _client.rpc(
      'get_trivia_round',
      params: {'round_size': size},
    );
    return (data as List)
        .map(
          (e) => TriviaQuestion.fromJson(Map<String, dynamic>.from(e as Map)),
        )
        .toList();
  }

  /// Una pregunta de una categoría (para la ruleta).
  Future<TriviaQuestion?> fetchQuestion(String category) async {
    final data = await _client.rpc(
      'get_trivia_question',
      params: {'p_category': category},
    );
    if (data == null) return null;
    return TriviaQuestion.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<TriviaAnswer> answer(int questionId, int choice) async {
    final data = await _client.rpc(
      'answer_trivia',
      params: {'question_id': questionId, 'choice': choice},
    );
    return TriviaAnswer.fromJson(Map<String, dynamic>.from(data as Map));
  }
}
