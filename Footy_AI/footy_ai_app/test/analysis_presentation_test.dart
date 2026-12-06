import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footy_ai_app/widgets/analysis_progress.dart';
import 'package:footy_ai_app/widgets/match_score_header.dart';

Future<void> capture(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final render =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await render.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await File(path).parent.create(recursive: true);
    await File(path).writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    if (Platform.environment['FOOTY_FONT_DIR'] case final String folder) {
      final icons = FontLoader('MaterialIcons');
      icons.addFont(
        File(
          '$folder/materialicons-regular.otf',
        ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
      );
      await icons.load();
      // The app currently falls back to Android's Roboto (no bundled Lexend).
      for (final family in ['Roboto', 'Lexend']) {
        final loader = FontLoader(family);
        loader.addFont(
          File(
            '$folder/roboto-regular.ttf',
          ).readAsBytes().then((bytes) => ByteData.sublistView(bytes)),
        );
        await loader.load();
      }
    }
  });
  testWidgets('activity advances independently without inventing goals', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AnalysisProgress(status: 'processing', progress: 35),
          ),
        ),
      ),
    );
    expect(find.text('35%'), findsOneWidget);
    expect(find.text('Tracking the ball'), findsNothing);
    await tester.pump(const Duration(seconds: 8));
    expect(find.text('Tracking the ball'), findsOneWidget);
    expect(find.text('35%'), findsOneWidget);
    expect(find.textContaining('goal detected'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('confirmed detections appear and failure stops motion', (
    tester,
  ) async {
    Widget screen(String status) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: AnalysisProgress(
            status: status,
            progress: 85,
            detections: const [
              {'id': 'goals', 'label': '1 goal detected'},
              {'id': 'goal-0', 'label': 'Chelsea scored'},
            ],
          ),
        ),
      ),
    );
    await tester.pumpWidget(screen('processing'));
    expect(find.text('1 goal detected'), findsOneWidget);
    expect(find.text('Chelsea scored'), findsOneWidget);
    await tester.pumpWidget(screen('failed'));
    await tester.pumpAndSettle();
    expect(find.text('Analysis paused'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('unknown scores remain unknown; long names fit a small phone', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: MatchScoreHeader.fromMatch({
              'teams': [
                {'teamName': 'A very long local football club name'},
                {'teamName': 'Another long community football club'},
              ],
            }),
          ),
        ),
      ),
    );
    expect(find.text('–  :  –'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  // Optional local render artifacts for the visual review; no baseline files.
  for (final size in [const Size(390, 844), const Size(768, 1024)]) {
    testWidgets('renders processing and score header at ${size.width}', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final boundary = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(fontFamily: 'Lexend'),
          home: RepaintBoundary(
            key: boundary,
            child: Scaffold(
              backgroundColor: const Color(0xFFF5F5F5),
              appBar: AppBar(
                title: const Text('Match analysis'),
                backgroundColor: const Color(0xFFF5F5F5),
              ),
              body: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: ListView(
                    padding: const EdgeInsets.all(24),
                    children: const [
                      AnalysisProgress(status: 'processing', progress: 64),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 22));
      expect(tester.takeException(), isNull);
      if (Platform.environment['FOOTY_RENDER_DIR'] case final String folder) {
        await capture(
          tester,
          boundary,
          '$folder/processing-${size.width.toInt()}.png',
        );
      }
      await tester.pumpWidget(
        MaterialApp(
          home: RepaintBoundary(
            key: boundary,
            child: Scaffold(
              backgroundColor: const Color(0xFFF5F5F5),
              appBar: AppBar(title: const Text('Match Highlights')),
              body: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  MatchScoreHeader.fromMatch(
                    const {
                      'teams': [
                        {'teamName': 'Liverpool', 'score': 3},
                        {'teamName': 'Real Madrid', 'score': 2},
                      ],
                    },
                    caption: 'Final score',
                    compact: false,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      if (Platform.environment['FOOTY_RENDER_DIR'] case final String folder) {
        await capture(
          tester,
          boundary,
          '$folder/highlights-${size.width.toInt()}.png',
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
