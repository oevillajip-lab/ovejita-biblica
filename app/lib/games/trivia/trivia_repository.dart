import 'package:supabase_flutter/supabase_flutter.dart';

/// Una pregunta tal como llega del servidor: SIN la respuesta correcta.
class TriviaQuestion {
  const TriviaQuestion({
    required this.id,
    required this.question,
    required this.options,
    this.reference,
    this.format = 'opciones',
  });

  final int id;
  final String question;
  final List<String> options;
  final String? reference;

  /// `opciones`, `verdadero_falso`, `completar` o `quien_dijo`.
  final String format;

  factory TriviaQuestion.fromJson(Map<String, dynamic> json) => TriviaQuestion(
    id: (json['id'] as num).toInt(),
    question: json['question'] as String,
    options: (json['options'] as List).cast<String>(),
    reference: json['reference'] as String?,
    format: (json['format'] as String?) ?? 'opciones',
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
      for (final k in const [
        'steps',
        'espigas',
        'talentos',
        'lamps',
        'next_lamp_in',
      ])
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

  /// Preguntas que el jugador no vio en los últimos 7 días. Con [books] se
  /// eligen de esos libros (paradas del mapa) y con [formats], de esos tipos.
  /// Si ya vio todas, la lista viene vacía.
  Future<List<TriviaQuestion>> fetchRound({
    int size = 5,
    List<String>? books,
    List<String>? formats,
  }) async {
    final data = await _client.rpc(
      'get_trivia_round',
      params: {'round_size': size, 'p_books': books, 'p_formats': formats},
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
    final data = Map<String, dynamic>.from(
      await _client.rpc(
        'answer_trivia',
        params: {'question_id': questionId, 'choice': choice},
      ) as Map,
    );
    if (data['ok'] != true) {
      throw TriviaRejected(data['reason'] as String? ?? 'error');
    }
    return TriviaAnswer.fromJson(data);
  }
}

/// El servidor no aceptó la respuesta (por ejemplo, la partida venció).
class TriviaRejected implements Exception {
  const TriviaRejected(this.reason);
  final String reason;
  @override
  String toString() => 'TriviaRejected($reason)';
}
