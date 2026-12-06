import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footy_ai_app/screens/ai_video_upload.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Picker extends ImagePicker {
  _Picker({this.recover = false});

  final bool recover;
  int? limit;
  final videos = [
    XFile.fromData(Uint8List.fromList([1, 2, 3]), path: 'first.mp4'),
    XFile.fromData(Uint8List.fromList([4, 5, 6]), path: 'second.mov'),
  ];

  @override
  Future<List<XFile>> pickMultiVideo({
    Duration? maxDuration,
    int? limit,
  }) async {
    this.limit = limit;
    return videos;
  }

  @override
  Future<LostDataResponse> retrieveLostData() async => recover
      ? LostDataResponse(type: RetrieveType.video, files: videos)
      : LostDataResponse.empty();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'Android selects videos through the streaming picker and uploads them in order',
    (tester) async {
      final picker = _Picker();
      final client = MockClient((request) async {
        if (request.url.path == '/api/features') {
          return http.Response('{"flags":{"batch_uploads":true}}', 200);
        }
        expect(request.method, 'POST');
        expect(request.url.path, '/api/batches');
        final first = request.body.indexOf('filename="first.mp4"');
        final second = request.body.indexOf('filename="second.mov"');
        expect(first, greaterThanOrEqualTo(0));
        expect(second, greaterThan(first));
        return http.Response('{"batch_id":"restored-match"}', 202);
      });

      await http.runWithClient(() async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(platform: TargetPlatform.android),
            home: AIVideoUpload(picker: picker),
            routes: {
              '/batch': (_) => const Scaffold(body: Text('Batch opened')),
            },
          ),
        );
        await tester.pumpAndSettle();
        final select = find.text('Select multiple videos');
        await tester.ensureVisible(select);
        await tester.tap(select);
        await tester.pumpAndSettle();
        expect(picker.limit, 20);
        expect(find.text('1. first.mp4'), findsOneWidget);
        expect(find.text('2. second.mov'), findsOneWidget);

        final submit = find.text('Detect the teams');
        await tester.scrollUntilVisible(submit, 200);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(find.text('Batch opened'), findsOneWidget);
      }, () => client);
    },
  );

  testWidgets('Android recovers a batch returned after activity recreation', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => http.Response('{"flags":{"batch_uploads":true}}', 200),
    );
    await http.runWithClient(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(platform: TargetPlatform.android),
          home: AIVideoUpload(picker: _Picker(recover: true)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('1. first.mp4'), findsOneWidget);
      expect(find.text('2. second.mov'), findsOneWidget);
    }, () => client);
  });
}
