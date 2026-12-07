import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footy_ai_app/screens/ai_match_summary.dart';
import 'package:footy_ai_app/screens/batch_analysis_screen.dart';
import 'package:footy_ai_app/widgets/clip_video_player.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  testWidgets('single video shows Complete Highlights above the score', (
    tester,
  ) async {
    final client = MockClient((request) async {
      final body = switch (request.url.path) {
        '/api/features' => {},
        '/api/matches/42' => {'reelUrl': '/api/processing/clips/job/reel.mp4'},
        _ => throw StateError('Unexpected request ${request.url.path}'),
      };
      return http.Response(jsonEncode(body), 200);
    });
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            settings: const RouteSettings(arguments: {'matchId': 42}),
            builder: (_) => const AIMatchSummary(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Complete Highlights'), findsOneWidget);
      final reel = find.byType(ClipVideoPlayer);
      expect(
        tester.widget<ClipVideoPlayer>(reel).clipPath,
        '/api/processing/clips/job/reel.mp4',
      );
      expect(
        tester.getTopLeft(reel).dy,
        lessThan(tester.getTopLeft(find.text('Final score')).dy),
      );
    }, () => client);
  });

  testWidgets('batch opens results and refreshes the same match summary', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var finished = 0;
    Map<String, dynamic> summary() => {
      'reelUrl': finished == 3 ? '/api/batches/batch/highlight' : null,
      'teams': [
        {'teamId': 1, 'teamName': 'First team'},
        {'teamId': 2, 'teamName': 'Second team'},
      ],
      'play': [
        {'teamId': 1, 'playId': 1, 'score': finished},
        {'teamId': 2, 'playId': 2, 'score': 0},
      ],
      'events': [
        for (var i = 1; i <= finished; i++)
          {
            'eventId': i,
            'videoIndex': i,
            'eventType': 'goal',
            'timeSec': i * 10,
            'teamName': 'First team',
          },
      ],
    };
    final client = MockClient((request) async {
      final body = switch (request.url.path) {
        '/api/features' => {
          'visible_event_types': ['goal'],
          'flags': {'batch_queue_modal': true},
        },
        '/api/batches/batch/summary' => summary(),
        '/api/batches/batch' => {
          'status': finished == 3 ? 'completed' : 'processing',
          'reel_url': summary()['reelUrl'],
          'chunks': [
            for (var i = 1; i <= 3; i++)
              {
                'name': 'Video $i',
                'chunk_id': '$i',
                'stage': i == 1
                    ? 'Reading match clock'
                    : 'Detecting match events',
                'progress_percent': i == 1 ? 10 : 36,
                'status': i <= finished
                    ? 'completed'
                    : i == finished + 1
                    ? 'processing'
                    : 'pending',
                if (i <= finished) 'match_id': i,
              },
          ],
        },
        _ => throw StateError('Unexpected request ${request.url.path}'),
      };
      return http.Response(jsonEncode(body), 200);
    });

    await http.runWithClient(() async {
      await tester.pumpWidget(
        const MaterialApp(home: BatchAnalysisScreen(batchId: 'batch')),
      );
      await tester.pump();
      expect(find.text('Processing video 1 of 3'), findsOneWidget);
      await tester.tap(find.text('Processing video 1 of 3 · 2 in queue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Processing queue'), findsOneWidget);
      expect(find.text('2 in queue'), findsOneWidget);
      expect(find.text('Up next: Video 2'), findsOneWidget);
      final queue = find.byType(BottomSheet);
      expect(
        find.descendant(of: queue, matching: find.text('10%')),
        findsOneWidget,
      );

      finished = 1;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      await tester.pump();
      expect(find.text('1 in queue'), findsOneWidget);
      expect(find.text('Up next: Video 3'), findsOneWidget);
      expect(find.text('Detecting match events'), findsOneWidget);
      expect(find.text('36%'), findsOneWidget);
      Navigator.of(tester.element(find.text('Processing queue'))).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      final state = tester.state(find.byType(AIMatchSummary));
      expect(find.text('Processing video 2 of 3 · 1 in queue'), findsOneWidget);
      expect(
        find.text('Available after all videos are processed.'),
        findsOneWidget,
      );
      expect(find.text('Video 1 · 0:10 · goal'), findsOneWidget);
      expect(find.byType(ClipVideoPlayer), findsNothing);

      finished = 2;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(tester.state(find.byType(AIMatchSummary)), same(state));
      expect(find.text('Processing video 3 of 3'), findsOneWidget);
      expect(find.text('Video 2 · 0:20 · goal'), findsOneWidget);

      finished = 3;
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      final reel = tester.widget<ClipVideoPlayer>(find.byType(ClipVideoPlayer));
      expect(reel.clipPath, '/api/batches/batch/highlight');
      expect(find.text('Complete Highlights'), findsOneWidget);
      expect(find.text('Processing video 3 of 3'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    }, () => client);
  });
}
