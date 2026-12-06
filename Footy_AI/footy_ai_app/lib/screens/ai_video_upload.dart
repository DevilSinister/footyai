import 'package:file_selector/file_selector.dart' show openFiles, XTypeGroup;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../services/feature_service.dart';

import '../services/processing_service.dart';
import '../services/session_service.dart';
import '../theme.dart';

class AIVideoUpload extends StatefulWidget {
  const AIVideoUpload({super.key, this.picker});

  final ImagePicker? picker;

  @override
  State<AIVideoUpload> createState() => _AIVideoUploadState();
}

class _AIVideoUploadState extends State<AIVideoUpload> {
  static const _maxVideos = 20;
  late final ImagePicker _picker = widget.picker ?? ImagePicker();
  XFile? _selectedVideo;
  bool _isPicking = false;
  bool _isSubmitting = false;
  bool _batchEnabled = false;
  List<XFile> _batch = [];
  String? _recentBatch;
  String? _batchPreferenceKey;
  double _uploadProgress = 0;

  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get _selectionDisabled => _isPicking || _isSubmitting;

  @override
  void initState() {
    super.initState();
    _loadBatchOptions();
    if (_isAndroid) _recoverVideoSelection();
  }

  Future<void> _loadBatchOptions() async {
    final flags = await FeatureService.load();
    final userId = await SessionService.getUserId();
    final prefs = await SharedPreferences.getInstance();
    final key = 'recent_batch.${AppConfig.processingApiBaseUrl}.$userId';
    if (!mounted) return;
    setState(() {
      _batchEnabled = flags.isOn('batch_uploads');
      _batchPreferenceKey = key;
      _recentBatch = prefs.getString(key);
    });
  }

  Future<void> _pickBatch() async {
    if (_selectionDisabled) return;
    setState(() => _isPicking = true);
    try {
      // Android file_selector puts all selected file bytes into one platform
      // message. image_picker copies videos in chunks and returns file paths.
      final videos = _isAndroid
          ? await _picker.pickMultiVideo(limit: _maxVideos)
          : await openFiles(
              acceptedTypeGroups: const [
                XTypeGroup(
                  label: 'Match videos',
                  extensions: ['mp4', 'mov', 'avi', 'mkv'],
                  mimeTypes: ['video/*'],
                  uniformTypeIdentifiers: ['public.movie'],
                ),
              ],
            );
      if (!mounted) return;
      _setPickedVideos(videos, validateBatch: true);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not select videos. $error')),
      );
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _recoverVideoSelection() async {
    setState(() => _isPicking = true);
    try {
      final lost = await _picker.retrieveLostData();
      if (!mounted || lost.isEmpty) return;
      if (lost.exception case final error?) throw error;
      if (lost.type != RetrieveType.video) return;
      final videos = lost.files ?? [?lost.file];
      _setPickedVideos(videos, validateBatch: videos.length > 1);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not restore the selection. Select the videos again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  void _setPickedVideos(List<XFile> videos, {bool validateBatch = false}) {
    if (videos.isEmpty) return;
    final supportedFormat = RegExp(
      r'\.(mp4|mov|avi|mkv)$',
      caseSensitive: false,
    );
    if (validateBatch &&
        (videos.length > _maxVideos ||
            videos.any((video) => !supportedFormat.hasMatch(video.name)))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Choose up to $_maxVideos MP4, MOV, AVI, or MKV videos.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _selectedVideo = videos.length == 1 ? videos.single : null;
      _batch = videos.length == 1 ? [] : List.of(videos);
    });
  }

  void _moveVideo(int from, int to) {
    setState(() {
      final video = _batch.removeAt(from);
      _batch.insert(to, video);
    });
  }

  Future<void> _submitBatch() async {
    setState(() {
      _isSubmitting = true;
      _uploadProgress = 0;
    });
    try {
      final userId = await SessionService.getUserId();
      final batchId = await ProcessingService.submitVideoBatch(
        videos: _batch,
        userId: userId,
        onProgress: _updateProgress,
      );
      if (!mounted) return;
      setState(() => _recentBatch = batchId);
      final preferenceKey = _batchPreferenceKey;
      if (preferenceKey != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(preferenceKey, batchId);
      }
      if (!mounted) return;
      Navigator.pushNamed(context, '/batch', arguments: batchId);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not upload videos. $error')),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _updateProgress(double progress) {
    if (mounted) {
      setState(() => _uploadProgress = progress.clamp(0, 1).toDouble());
    }
  }

  Future<void> _pickVideo() async {
    if (_selectionDisabled) return;
    setState(() => _isPicking = true);
    try {
      final video = await _picker.pickVideo(source: ImageSource.gallery);
      if (!mounted || video == null) return;
      _setPickedVideos([video]);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to open the video library: $error')),
      );
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _submitFile() async {
    if (_batch.isNotEmpty) {
      await _submitBatch();
      return;
    }
    final video = _selectedVideo;
    if (video == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a match video first.')),
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
      _uploadProgress = 0;
    });
    final userId = await SessionService.getUserId();
    final jobId = await ProcessingService.submitVideoFile(
      filePath: video.path,
      userId: userId,
      onProgress: _updateProgress,
    );
    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (jobId == null || jobId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Upload failed. ${ProcessingService.lastError ?? 'Check the server address and try again.'}',
          ),
        ),
      );
      return;
    }
    Navigator.pushNamed(context, '/processing', arguments: {'jobId': jobId});
  }

  @override
  Widget build(BuildContext context) {
    final hasBatch = _batch.isNotEmpty;
    final videoName = hasBatch
        ? '${_batch.length} videos selected'
        : _selectedVideo?.name ?? 'No video selected';
    final progressText = _isSubmitting
        ? '${(_uploadProgress * 100).round()}% uploaded'
        : hasBatch
        ? 'Ready to upload videos from one match'
        : _selectedVideo == null
        ? 'Choose an MP4, MOV, AVI, or MKV file'
        : 'Ready to find the two kits';

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: const Text('New Analysis'),
        backgroundColor: AppColors.backgroundLight,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Text(
                  'Add your match video',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Footy AI finds two representative players first. You will name the teams from those images before analysis begins.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                Semantics(
                  button: true,
                  label: 'Select a match video',
                  child: InkWell(
                    onTap: _selectionDisabled ? null : _pickVideo,
                    borderRadius: BorderRadius.circular(16),
                    child: Ink(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.55),
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.video_library_outlined,
                            color: AppColors.primary,
                            size: 48,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            videoName,
                            maxLines: 2,
                            textAlign: TextAlign.center,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            progressText,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (hasBatch) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Choose videos from the same match. They process in this order.',
                  ),
                  for (final (index, video) in _batch.indexed)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${index + 1}. ${video.name}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Move earlier',
                            onPressed: _isSubmitting || index == 0
                                ? null
                                : () => _moveVideo(index, index - 1),
                            icon: const Icon(Icons.arrow_upward),
                          ),
                          IconButton(
                            tooltip: 'Move later',
                            onPressed:
                                _isSubmitting || index == _batch.length - 1
                                ? null
                                : () => _moveVideo(index, index + 1),
                            icon: const Icon(Icons.arrow_downward),
                          ),
                        ],
                      ),
                    ),
                ],
                if (_isSubmitting) ...[
                  const SizedBox(height: 16),
                  LinearProgressIndicator(value: _uploadProgress),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _selectionDisabled ? null : _pickVideo,
                  icon: const Icon(Icons.folder_open_outlined),
                  label: const Text('Select video'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.black,
                  ),
                ),
                if (_batchEnabled) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _selectionDisabled ? null : _pickBatch,
                    icon: const Icon(Icons.video_library_outlined),
                    label: const Text('Select multiple videos'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.black,
                    ),
                  ),
                ],
                if (_recentBatch != null)
                  TextButton(
                    onPressed: _isSubmitting
                        ? null
                        : () => Navigator.pushNamed(
                            context,
                            '/batch',
                            arguments: _recentBatch,
                          ),
                    child: const Text('Open last video batch'),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _selectionDisabled ? null : _submitFile,
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome),
                  label: Text(
                    _isSubmitting ? 'Uploading…' : 'Detect the teams',
                  ),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(56),
                    backgroundColor: AppColors.textPrimary,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
