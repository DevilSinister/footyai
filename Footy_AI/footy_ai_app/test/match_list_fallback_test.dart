import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:footy_ai_app/services/api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('older match lists retrieve saved team names and scores', () async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/matches') {
        return http.Response(
          jsonEncode([
            {'matchId': 23},
            {
              'matchId': 24,
              'teams': [
                {'teamName': 'Already', 'score': 1},
                {'teamName': 'Loaded', 'score': 0},
              ],
            },
          ]),
          200,
        );
      }
      expect(request.url.path, '/api/matches/23');
      return http.Response(
        jsonEncode({
          'teams': [
            {'teamId': 10, 'teamName': 'Chelsea'},
            {'teamId': 20, 'teamName': 'Liverpool'},
          ],
          'play': [
            {'teamId': 20, 'score': 2},
            {'teamId': 10, 'score': 1},
          ],
        }),
        200,
      );
    });
    await http.runWithClient(() async {
      final matches = await ApiService.fetchRecentMatches(userId: 1);
      expect(matches[0]['teams'], [
        {'teamId': 10, 'teamName': 'Chelsea', 'score': 1},
        {'teamId': 20, 'teamName': 'Liverpool', 'score': 2},
      ]);
      expect(matches[1]['teams'][0]['teamName'], 'Already');
    }, () => client);
  });
}
