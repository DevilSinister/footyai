import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footy_ai_app/screens/batch_analysis_screen.dart';
import 'package:footy_ai_app/widgets/clip_video_player.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('shows completed results and retries a failed batch video', (
    tester,
  ) async {
    var retried = false;
    final client = MockClient((request) async {
      if (request.method == 'POST') {
        expect(request.url.path, '/api/batches/batch/chunks/second/retry');
        retried = true;
        return http.Response('{"status":"queued"}', 202);
      }
      if (request.url.path == '/api/features') {
        return http.Response('{"flags":{"batch_queue_modal":false}}', 200);
      }
      if (request.url.path == '/api/batches/batch/summary') {
        return http.Response(
          jsonEncode({
            'reelUrl': retried ? '/api/batches/batch/highlight' : null,
            'teams': [
              {'teamId': 1, 'teamName': 'Chelsea'},
              {'teamId': 2, 'teamName': 'Everton'},
            ],
            'play': [
              {'teamId': 1, 'score': 1},
              {'teamId': 2, 'score': 0},
            ],
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode({
          'status': retried ? 'completed' : 'processing',
          'order': retried ? ['first', 'second'] : [],
          'reel_url': retried ? '/api/batches/batch/highlight' : null,
          'chunks': [
            {
              'chunk_id': 'first',
              'name': 'first.mp4',
              'status': 'completed',
              'stage': 'Analysis complete',
              'match_id': 42,
              'clock': {'label': '05:20'},
              'score_sheet': [
                {'team_name': 'Chelsea', 'score': 1},
              ],
            },
            {
              'chunk_id': 'second',
              'name': 'second.mp4',
              'status': retried ? 'completed' : 'failed',
              'stage': retried ? 'Analysis complete' : 'Processing failed',
              'match_id': retried ? 43 : null,
              'error': 'Video needs a retry.',
            },
          ],
        }),
        200,
      );
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(home: BatchAnalysisScreen(batchId: 'batch')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Video 2 of 2 needs attention'), findsOneWidget);
      await tester.tap(find.text('Video 2 of 2 needs attention'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.byIcon(Icons.keyboard_arrow_up), findsNothing);
      expect(find.text('Chelsea vs Everton'), findsOneWidget);
      expect(find.text('Video needs a retry.'), findsOneWidget);
      expect(find.byType(ClipVideoPlayer), findsNothing);

      await tester.ensureVisible(find.text('Retry video'));
      await tester.tap(find.text('Retry video'));
      await tester.pumpAndSettle();
      expect(retried, isTrue);
      expect(find.text('Video 2 of 2 needs attention'), findsNothing);
      expect(
        tester.widget<ClipVideoPlayer>(find.byType(ClipVideoPlayer)).clipPath,
        '/api/batches/batch/highlight',
      );

      await tester.pumpWidget(const SizedBox());
    }, () => client);
  });
}
