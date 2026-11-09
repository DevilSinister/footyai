import 'package:flutter_test/flutter_test.dart';
import 'package:footy_ai_app/screens/ai_match_summary.dart';
import 'package:footy_ai_app/services/feature_service.dart';

void main() {
  group('FeatureFlags', () {
    test('reads the visible event types and switches from /api/features', () {
      final flags = FeatureFlags.fromJson({
        'flags': {'detect_passes': true, 'passer_name': false},
        'visible_event_types': ['goal', 'PASS'],
        'features': [],
      });
      expect(flags.shows('goal'), isTrue);
      expect(flags.shows('pass'), isTrue);
      expect(flags.shows('foul'), isFalse);
      expect(flags.isOn('detect_passes'), isTrue);
      expect(flags.isOn('passer_name'), isFalse);
      expect(flags.isOn('unknown_switch'), isFalse);
    });

    test('the fallback matches the server default switches', () {
      const flags = FeatureFlags.fallback;
      expect(flags.shows('goal'), isTrue);
      expect(flags.shows('foul'), isTrue);
      expect(flags.shows('yellow_card'), isFalse);
      expect(flags.shows('pass'), isFalse);
      expect(flags.shows('save'), isFalse);
      expect(flags.shows('shot'), isFalse);
    });
  });

  group('Match event titles', () {
    test('a named pass shows passer and receiver', () {
      final event = MatchEvent.fromJson({
        'eventType': 'pass',
        'teamName': 'real madrid',
        'detectedJerseyNo': 8,
        'detectedPlayerName': 'luka modric',
        'receiverJerseyNo': 10,
        'receiverName': 'kylian mbappe',
      });
      expect(event.title, 'Real Madrid pass: #8 Luka Modric → #10 Kylian Mbappe');
    });

    test('an unnamed pass shows the team only', () {
      final event = MatchEvent.fromJson({'eventType': 'pass', 'teamName': 'real madrid'});
      expect(event.title, 'Real Madrid pass');
    });

    test('a goal names the scorer row, not the event-level (last) player', () {
      final event = MatchEvent.fromJson({
        'eventType': 'goal',
        'teamName': 'real madrid',
        // Event-level fields from an older server: the assister.
        'jerseyNumber': 10,
        'playerName': 'kylian mbappe',
        // The occurrence row: the scorer.
        'detectedJerseyNo': 7,
        'detectedPlayerName': 'vinicius junior',
      });
      expect(event.title, 'Real Madrid — #7 Vinicius Junior scored');
    });

    test('a foul names fouler and fouled', () {
      final event = MatchEvent.fromJson({
        'eventType': 'foul',
        'teamName': 'levante',
        'detectedJerseyNo': 4,
        'detectedPlayerName': 'adrián de la fuente',
        'receiverJerseyNo': 16,
        'receiverName': 'isaac romero',
      });
      expect(
        event.title,
        'Levante foul by #4 Adrián De La Fuente on #16 Isaac Romero',
      );
    });

    test('events without a team read as their type', () {
      expect(MatchEvent.fromJson({'eventType': 'corner'}).title, 'Corner');
      expect(MatchEvent.fromJson({'eventType': 'free_kick'}).title, 'Free kick');
      expect(MatchEvent.fromJson({'eventType': 'foul'}).title, 'Foul');
      expect(
        MatchEvent.fromJson({
          'eventType': 'yellow_card',
          'teamName': 'sevilla',
          'detectedJerseyNo': 24,
          'detectedPlayerName': 'youssouf fofana',
        }).title,
        'Yellow card: #24 Youssouf Fofana (Sevilla)',
      );
    });

    test('goals are unchanged', () {
      final event = MatchEvent.fromJson({
        'eventType': 'goal',
        'teamName': 'real madrid',
        'detectedJerseyNo': 7,
        'detectedPlayerName': 'vinicius junior',
      });
      expect(event.title, 'Real Madrid — #7 Vinicius Junior scored');
    });
  });
}
