import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/app_scope.dart';
import '../../core/push/push_service.dart';
import '../../core/ui/app_background.dart';
import '../../core/ui/nav_buttons.dart';

/// Turno de un duelo: 5 preguntas con reloj. Al terminar se mandan las
/// respuestas al servidor, que cuenta los aciertos. Si el rival ya jugó,
/// se ve quién ganó; si no, queda esperando su turno.
class DuelScreen extends StatefulWidget {
  const DuelScreen({
    super.key,
    required this.duelId,
    required this.rivalName,
    required this.questions,
  });

  final int duelId;
  final String rivalName;
  final List<dynamic> questions;

  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

class _DuelScreenState extends State<DuelScreen> {
  static const _seconds = 20;
  int _i = 0;
  final List<int?> _answers = [];
  int? _chosen;
  int _left = _seconds;
  Timer? _timer;
  bool _sending = false;
  Map<String, dynamic>? _result;

  Map<String, dynamic> get _q =>
      Map<String, dynamic>.from(widget.questions[_i] as Map);

  @override
  void initState() {
    super.initState();
    _startClock();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startClock() {
    _timer?.cancel();
    _left = _seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _left--);
      if (_left <= 0) _pick(null);
    });
  }

  void _pick(int? choice) {
    if (_chosen != null || _sending || _result != null) return;
    _timer?.cancel();
    setState(() => _chosen = choice ?? -1);
    Future.delayed(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _answers.add(choice);
      if (_answers.length >= widget.questions.length) {
        _send();
      } else {
        setState(() {
          _i++;
          _chosen = null;
        });
        _startClock();
      }
    });
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      final r = await AppScope.of(context).client.rpc<dynamic>(
        'submit_duel',
        params: {
          'p_duel': widget.duelId,
          'p_answers': [for (final a in _answers) a ?? -1],
        },
      );
      if (!mounted) return;
      final res = r is Map ? Map<String, dynamic>.from(r) : {'ok': false};
      if (res['ok'] == true) {
        unawaited(PushService.notify('duel', {'duel_id': widget.duelId}));
      }
      setState(() {
        _sending = false;
        _result = res;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _sending = false;
          _result = {'ok': false};
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppBackground(
        showHills: false,
        child: SafeArea(
          child: Column(
            children: [
              GameTopBar(title: 'Duelo con ${widget.rivalName}'),
              Expanded(
                child: _result != null
                    ? _resultView()
                    : (_sending
                          ? const Center(child: CircularProgressIndicator())
                          : _questionView()),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _questionView() {
    final q = _q;
    final options = [for (final o in q['options'] as List) '$o'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Pregunta ${_i + 1} de ${widget.questions.length}',
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: Color(0xFF3E2723),
                ),
              ),
              const Spacer(),
              Icon(
                Icons.timer_rounded,
                color: _left <= 5
                    ? const Color(0xFFE53935)
                    : const Color(0xFF6D4C41),
              ),
              const SizedBox(width: 4),
              Text(
                '$_left',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  color: _left <= 5
                      ? const Color(0xFFE53935)
                      : const Color(0xFF3E2723),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: _left / _seconds,
              minHeight: 8,
              color: const Color(0xFFF57C00),
              backgroundColor: const Color(0x33000000),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF5D4037), width: 3),
            ),
            child: Text(
              '${q['question']}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: Color(0xFF3E2723),
              ),
            ),
          ),
          const SizedBox(height: 16),
          for (var k = 0; k < options.length; k++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: _chosen == k
                    ? const Color(0xFFFFE08A)
                    : const Color(0xFFFFF8E8),
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _pick(k),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF5D4037),
                        width: 2,
                      ),
                    ),
                    child: Text(
                      options[k],
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF3E2723),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _resultView() {
    final r = _result!;
    if (r['ok'] != true) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No se pudo guardar tu turno. Revisa tu conexión.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
      );
    }
    final score = (r['score'] as num?)?.toInt() ?? 0;
    final rival = (r['rival_score'] as num?)?.toInt();
    final correct = [
      for (final c in (r['correct'] as List? ?? [])) (c as num).toInt(),
    ];
    final String title;
    if (rival == null) {
      title =
          '¡Acertaste $score de ${widget.questions.length}!\n'
          'Ahora le toca a ${widget.rivalName}.';
    } else if (score > rival) {
      title = '¡Ganaste! $score a $rival';
    } else if (score == rival) {
      title = '¡Empate! $score a $rival';
    } else {
      title = 'Ganó ${widget.rivalName}: $rival a $score';
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF4CC),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFF9A825), width: 3),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Color(0xFF3E2723),
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (var k = 0; k < widget.questions.length; k++)
          _review(k, correct.length > k ? correct[k] : -1),
      ],
    );
  }

  Widget _review(int k, int right) {
    final q = Map<String, dynamic>.from(widget.questions[k] as Map);
    final options = [for (final o in q['options'] as List) '$o'];
    final mine = _answers.length > k ? _answers[k] : null;
    final ok = mine != null && mine == right;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ok ? const Color(0xFFDFF5D8) : const Color(0xFFFDE0DE),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF5D4037), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${q['question']}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            right >= 0 && right < options.length
                ? 'Respuesta: ${options[right]}'
                : '',
            style: const TextStyle(
              fontWeight: FontWeight.w900,
              color: Color(0xFF2E7D32),
            ),
          ),
          if (q['reference'] != null)
            Text(
              '${q['reference']}',
              style: const TextStyle(color: Color(0xFF6D4C41)),
            ),
        ],
      ),
    );
  }
}
