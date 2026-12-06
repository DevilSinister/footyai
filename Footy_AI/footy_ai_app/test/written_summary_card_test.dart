import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footy_ai_app/widgets/written_summary_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('generates a saved clip recap and retries a model error', (
    tester,
  ) async {
    var calls = 0;
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/matches/42/written-summary');
      calls++;
      return calls == 1
          ? http.Response('{"detail":"Start Ollama on the server."}', 503)
          : http.Response('{"summary":"Cole Palmer scores for Chelsea."}', 200);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: WrittenSummaryCard(matchId: '42')),
        ),
      );
      await tester.tap(find.text('Generate written summary'));
      await tester.pumpAndSettle();
      expect(find.text('Start Ollama on the server.'), findsOneWidget);
      await tester.tap(find.text('Retry written summary'));
      await tester.pumpAndSettle();
      expect(find.text('Cole Palmer scores for Chelsea.'), findsOneWidget);
      expect(calls, 2);
    }, () => client);
  });
}
