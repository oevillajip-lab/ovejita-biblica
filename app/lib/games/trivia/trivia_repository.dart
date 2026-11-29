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
    required this.balance,
    this.pointsAwarded = 0,
    this.points,
    this.streak = 0,
    this.explanation,
    this.reference,
  });

  final bool correct;
  final int correctIndex;
  final int stepsAwarded;
  final int balance;

  /// Puntos de experiencia ganados con esta respuesta.
  final int pointsAwarded;

  /// Puntos totales del jugador (null si el servidor aún no los envía).
  final int? points;

  /// Aciertos seguidos.
  final int streak;
  final String? explanation;
  final String? reference;

  factory TriviaAnswer.fromJson(Map<String, dynamic> json) => TriviaAnswer(
    correct: json['correct'] == true,
    correctIndex: (json['correct_index'] as num).toInt(),
    stepsAwarded: (json['steps_awarded'] as num?)?.toInt() ?? 0,
    balance: (json['balance'] as num?)?.toInt() ?? 0,
    pointsAwarded: (json['points_awarded'] as num?)?.toInt() ?? 0,
    points: (json['points'] as num?)?.toInt(),
    streak: (json['streak'] as num?)?.toInt() ?? 0,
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

  Future<TriviaAnswer> answer(int questionId, int choice) async {
    final data = await _client.rpc(
      'answer_trivia',
      params: {'question_id': questionId, 'choice': choice},
    );
    return TriviaAnswer.fromJson(Map<String, dynamic>.from(data as Map));
  }
}
