import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../config/app_config.dart';
import '../models/team_option.dart';

class ProcessingService {
  static String get _processingBaseUrl => AppConfig.processingApiBaseUrl;
  static String? lastError;

  static Future<String?> submitVideoUrl({
    required String videoUrl,
    int? userId,
  }) async {
    try {
      lastError = null;
      final response = await http
          .post(
            Uri.parse('$_processingBaseUrl/api/processing/submit-url'),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'video_url': videoUrl, 'user_id': userId}),
          )
          .timeout(const Duration(seconds: 90));

      if (response.statusCode != 200 && response.statusCode != 202) {
        lastError = 'Server returned ${response.statusCode}: ${response.body}';
        return null;
      }
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data['job_id'] as String?;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  static Future<String?> submitVideoFile({
    required String filePath,
    int? userId,
    void Function(double progress)? onProgress,
  }) async {
    try {
      lastError = null;
      final request = _ProgressMultipartRequest(
        'POST',
        Uri.parse('$_processingBaseUrl/api/processing/submit-file'),
        onProgress: onProgress,
      );

      if (userId != null) {
        request.fields['user_id'] = userId.toString();
      }
      request.files.add(await http.MultipartFile.fromPath('video', filePath));
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);

      if (response.statusCode != 200 && response.statusCode != 202) {
        lastError = 'Server returned ${response.statusCode}: ${response.body}';
        return null;
      }

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return data['job_id'] as String?;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  static Future<String> submitVideoBatch({
    required List<XFile> videos,
    int? userId,
    void Function(double progress)? onProgress,
  }) async {
    final request = _ProgressMultipartRequest(
      'POST',
      Uri.parse('$_processingBaseUrl/api/batches'),
      onProgress: onProgress,
    );
    if (userId != null) request.fields['user_id'] = userId.toString();
    for (final video in videos) {
      request.files.add(
        http.MultipartFile(
          'videos',
          video.openRead(),
          await video.length(),
          filename: video.name,
        ),
      );
    }
    final response = await http.Response.fromStream(await request.send());
    final data = _batchResponse(response);
    return data['batch_id'] as String;
  }

  static Future<Map<String, dynamic>> batchRequest(
    String batchId, {
    String? action,
    Map<String, dynamic>? body,
  }) async {
    final base = '$_processingBaseUrl/api/batches/$batchId';
    final response =
        await (action == null
                ? http.get(Uri.parse(base))
                : http.post(
                    Uri.parse('$base/$action'),
                    headers: const {'Content-Type': 'application/json'},
                    body: body == null ? null : jsonEncode(body),
                  ))
            .timeout(const Duration(seconds: 30));
    return _batchResponse(response);
  }

  static Future<Map<String, dynamic>> batchSummary(String batchId) async {
    final response = await http
        .get(Uri.parse('$_processingBaseUrl/api/batches/$batchId/summary'))
        .timeout(const Duration(seconds: 30));
    return _batchResponse(response);
  }

  static Future<String> generateBatchRecap(String batchId) async {
    final response = await http
        .post(
          Uri.parse('$_processingBaseUrl/api/batches/$batchId/written-summary'),
        )
        .timeout(const Duration(seconds: 120));
    return _batchResponse(response)['summary'] as String;
  }

  static Map<String, dynamic> _batchResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    String? detail;
    try {
      final data = jsonDecode(response.body);
      if (data is Map && data['detail'] is String) {
        detail = data['detail'] as String;
      }
    } on FormatException {
      // A proxy may return a plain-text error instead of FastAPI JSON.
    }
    throw Exception(detail ?? 'Server returned HTTP ${response.statusCode}.');
  }

  static Future<Map<String, dynamic>?> getStatus(String jobId) async {
    try {
      // Cleared per call. Without this, a failure from an earlier request stayed
      // in lastError and surfaced on the next successful poll.
      lastError = null;
      final response = await http
          .get(
            Uri.parse('$_processingBaseUrl/api/processing/status/$jobId'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 60));
      if (response.statusCode != 200 && response.statusCode != 202) return null;
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  static Future<Map<String, dynamic>?> getResult(String jobId) async {
    try {
      lastError = null;
      final response = await http
          .get(
            Uri.parse('$_processingBaseUrl/api/processing/result/$jobId'),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 60));
      if (response.statusCode != 200 && response.statusCode != 202) return null;
      return jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  static Future<List<TeamOption>>? _teams;

  /// Teams with a squad in the database, fetched once per app run.
  ///
  /// A failed fetch is not kept, so the next call retries.
  static Future<List<TeamOption>> listTeams() {
    final cached = _teams;
    if (cached != null) return cached;
    final future = _fetchTeams();
    _teams = future;
    future.catchError((Object _) {
      if (identical(_teams, future)) _teams = null;
      return const <TeamOption>[];
    });
    return future;
  }

  static Future<List<TeamOption>> _fetchTeams() async {
    final response = await http
        .get(
          Uri.parse('$_processingBaseUrl/api/teams'),
          headers: const {'Accept': 'application/json'},
        )
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw Exception(
        'Server returned ${response.statusCode} for the team list.',
      );
    }
    return (jsonDecode(response.body) as List<dynamic>)
        .whereType<Map<String, dynamic>>()
        .map(TeamOption.fromJson)
        .toList();
  }

  /// Confirms the two teams picked from the database list, by id.
  static Future<bool> confirmTeams({
    required String jobId,
    required TeamOption team1,
    required TeamOption team2,
  }) async {
    try {
      lastError = null;
      final response = await http
          .post(
            Uri.parse(
              '$_processingBaseUrl/api/processing/confirm-teams/$jobId',
            ),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'team_1_id': team1.id,
              'team_2_id': team2.id,
              'team_1_name': team1.name,
              'team_2_name': team2.name,
            }),
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode == 200 || response.statusCode == 202) {
        return true;
      }
      lastError = 'Server returned ${response.statusCode}: ${response.body}';
      return false;
    } catch (error) {
      lastError = error.toString();
      return false;
    }
  }
}

class _ProgressMultipartRequest extends http.MultipartRequest {
  _ProgressMultipartRequest(super.method, super.url, {this.onProgress});

  final void Function(double progress)? onProgress;

  @override
  http.ByteStream finalize() {
    final byteStream = super.finalize();
    final total = contentLength;
    if (onProgress == null || total <= 0) return byteStream;

    var sent = 0;
    final stream = byteStream.transform<List<int>>(
      StreamTransformer<List<int>, List<int>>.fromHandlers(
        handleData: (List<int> data, EventSink<List<int>> sink) {
          sent += data.length;
          onProgress!(sent / total);
          sink.add(data);
        },
      ),
    );
    return http.ByteStream(stream);
  }
}
