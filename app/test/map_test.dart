import 'package:flutter_test/flutter_test.dart';
import 'package:ovejita_biblica/features/adventure/adventure_map.dart';
import 'package:ovejita_biblica/features/bible/bible_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('el mapa carga y cada parada apunta a un capítulo que existe', () async {
    final map = await AdventureMap.load();
    expect(map.zones.first.id, 'eden');
    expect(map.totalStops, greaterThan(50));
    final bible = BibleRepository();
    for (final z in map.zones.where((z) => z.ready)) {
      for (final s in z.stops) {
        expect(s.x, inInclusiveRange(0, 1));
        expect(s.y, inInclusiveRange(0, 1));
        final verses = await bible.chapter(s.bookId, s.chapter);
        expect(verses, isNotEmpty, reason: '${z.id}: ${s.title}');
      }
    }
    expect(map.firstStopIndex(1), map.zones.first.stops.length);
  });
}
