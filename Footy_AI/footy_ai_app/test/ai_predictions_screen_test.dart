import 'package:flutter_test/flutter_test.dart';
import 'package:footy_ai_app/screens/ai_predictions_screen.dart';

void main() {
  test('match history sorts by date and uses match id as a tie-breaker', () {
    final matches = [
      {'matchId': 1, 'matchDate': '2026-12-01T10:00:00'},
      {'matchId': 2, 'matchDate': '2027-01-01T10:00:00'},
      {'matchId': 3, 'matchDate': '2027-01-01T10:00:00'},
      {'matchId': 4, 'matchDate': 'not-a-date'},
    ];

    final sorted = sortMatchHistoryNewestFirst(matches);

    expect(sorted.map((match) => match['matchId']), [3, 2, 1, 4]);
  });

  test('scoreline includes both team names and scores', () {
    final match = {
      'matchId': 12,
      'homeTeam': 'Real Madrid',
      'homeScore': 3,
      'awayTeam': 'Liverpool',
      'awayScore': 0,
    };

    expect(matchScoreline(match), 'Real Madrid 3 - 0 Liverpool');
  });

  test('scoreline supports the nested teams payload', () {
    final match = {
      'matchId': 12,
      'teams': [
        {'teamName': 'Real Madrid', 'score': 3},
        {'teamName': 'Liverpool', 'score': 0},
      ],
    };

    expect(matchScoreline(match), 'Real Madrid 3 - 0 Liverpool');
  });
}
