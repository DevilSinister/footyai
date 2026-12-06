import 'dart:async';

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../models/team_option.dart';
import '../services/processing_service.dart';
import '../theme.dart';
import '../widgets/kit_sample_viewer.dart';
import '../widgets/team_picker_sheet.dart';
import '../widgets/analysis_progress.dart';
import 'ai_match_summary.dart';

class BatchAnalysisScreen extends StatefulWidget {
  const BatchAnalysisScreen({super.key, required this.batchId});

  final String batchId;

  @override
  State<BatchAnalysisScreen> createState() => _BatchAnalysisScreenState();
}

class _BatchAnalysisScreenState extends State<BatchAnalysisScreen> {
  Timer? _timer;
  Map<String, dynamic>? _batch;
  String? _error;
  Map<String, dynamic>? _summary;
  String? _summaryVersion;
  bool _loading = false;
  bool _acting = false;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_acting && _batch?['status'] != 'completed') _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final batch = await ProcessingService.batchRequest(widget.batchId);
      final completedIds = _chunks(batch)
          .where(
            (chunk) =>
                chunk['status'] == 'completed' && chunk['excluded'] != true,
          )
          .map((chunk) => chunk['match_id'])
          .toList();
      final version = '$completedIds/${batch['reel_url']}';
      final summary = completedIds.isNotEmpty && version != _summaryVersion
          ? await ProcessingService.batchSummary(widget.batchId)
          : _summary;
      if (!mounted) return;
      setState(() {
        _batch = batch;
        _summary = summary;
        _summaryVersion = version;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Could not load batch. $error');
    } finally {
      _loading = false;
    }
  }

  Future<void> _act(String action, {Map<String, dynamic>? body}) async {
    if (_acting) return;
    setState(() => _acting = true);
    try {
      await ProcessingService.batchRequest(
        widget.batchId,
        action: action,
        body: body,
      );
      if (!mounted) return;
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  List<Map<String, dynamic>> _chunks(Map<String, dynamic>? batch) =>
      (batch?['chunks'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  @override
  Widget build(BuildContext context) {
    final batch = _batch;
    final included = _chunks(
      batch,
    ).where((chunk) => chunk['excluded'] != true).toList();
    final waiting = included
        .where((chunk) => chunk['status'] != 'completed')
        .toList();
    final pending = waiting
        .where((chunk) => chunk['status'] == 'pending')
        .length;
    final active = waiting.firstOrNull;
    final activeStatus = active?['status'];
    final activeNumber = active == null ? null : included.indexOf(active) + 1;
    final status = batch?['status'];
    final knownTeams = (batch?['team_names'] as List? ?? const [])
        .whereType<String>()
        .map((name) => name.toLowerCase())
        .toSet();
    final actions = waiting.where(
      (chunk) => switch (chunk['status']) {
        'awaiting_team_confirmation' || 'failed' => true,
        _ => false,
      },
    );
    final queueActions = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextButton(
              onPressed: _load,
              child: Text('$error Try again'),
            ),
          ),
        for (final chunk in actions)
          _chunkActions(chunk, knownTeams, canExclude: included.length > 1),
      ],
    );
    final progressLabel = switch (activeStatus) {
      'failed' => 'Video $activeNumber of ${included.length} needs attention',
      'awaiting_team_confirmation' =>
        'Confirm kits for video $activeNumber of ${included.length}',
      _ when active != null =>
        'Processing video $activeNumber of ${included.length}',
      _ when status == 'assembling' => 'Building the master reel…',
      _ => null,
    };

    if (_summary case final summary?) {
      return AIMatchSummary(
        batchId: widget.batchId,
        batchStatus: status as String?,
        batchSummary: summary,
        batchError: batch?['error'] as String?,
        onRetryReel: _acting ? null : () => _act('retry-highlight'),
        queueActions: queueActions,
        bottomBar: progressLabel == null
            ? null
            : _progressBar(progressLabel, pending, active, status),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(title: const Text('Match videos')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (progressLabel != null) ...[
                  Text(
                    progressLabel,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (pending > 0) Text('$pending in queue'),
                  if (active?['name'] case final String name) Text(name),
                ],
                if (activeStatus != null &&
                    activeStatus != 'failed' &&
                    activeStatus != 'awaiting_team_confirmation') ...[
                  const SizedBox(height: 16),
                  AnalysisProgress(
                    status: activeStatus.toString(),
                    progress: _percent(active),
                    connected: _error == null,
                    detections: (active?['detections'] as List? ?? const [])
                        .whereType<Map<String, dynamic>>()
                        .toList(),
                  ),
                ],
                if (batch == null && _error == null)
                  const LinearProgressIndicator(),
                queueActions,
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _percent(Map<String, dynamic>? chunk) =>
      (chunk?['progress_percent'] as num?)?.toDouble() ?? 0;

  Widget _progressBar(
    String label,
    int pending,
    Map<String, dynamic>? active,
    Object? status,
  ) {
    final busy =
        active?['status'] == 'queued' ||
        active?['status'] == 'detecting_teams' ||
        active?['status'] == 'processing';
    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 4,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  pending > 0 ? '$label · $pending in queue' : label,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              if (busy || status == 'assembling') ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: busy ? (_percent(active) / 100).clamp(0.0, 1.0) : null,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _chunkActions(
    Map<String, dynamic> chunk,
    Set<String> knownTeams, {
    required bool canExclude,
  }) {
    final id = chunk['chunk_id'] as String;
    return Padding(
      key: ValueKey(id),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            chunk['name'] as String,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (chunk['status'] == 'awaiting_team_confirmation')
            _BatchTeamConfirmation(
              busy: _acting,
              knownTeams: knownTeams,
              candidates: (chunk['team_candidates'] as List? ?? const [])
                  .whereType<Map<String, dynamic>>()
                  .toList(),
              onConfirm: (first, second) => _act(
                'chunks/$id/teams',
                body: {'team_1_id': first.id, 'team_2_id': second.id},
              ),
            )
          else ...[
            Text(chunk['error']?.toString() ?? 'Analysis failed.'),
            Wrap(
              children: [
                TextButton(
                  onPressed: _acting ? null : () => _act('chunks/$id/retry'),
                  child: const Text('Retry video'),
                ),
                if (canExclude)
                  TextButton(
                    onPressed: _acting
                        ? null
                        : () => _act('chunks/$id/exclude'),
                    child: const Text('Exclude video'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BatchTeamConfirmation extends StatefulWidget {
  const _BatchTeamConfirmation({
    required this.candidates,
    required this.onConfirm,
    required this.busy,
    required this.knownTeams,
  });

  final List<Map<String, dynamic>> candidates;
  final Future<void> Function(TeamOption, TeamOption) onConfirm;
  final bool busy;
  final Set<String> knownTeams;

  @override
  State<_BatchTeamConfirmation> createState() => _BatchTeamConfirmationState();
}

class _BatchTeamConfirmationState extends State<_BatchTeamConfirmation> {
  final _teams = <TeamOption?>[null, null];
  bool _picking = false;

  Future<void> _pick(int index) async {
    setState(() => _picking = true);
    try {
      final teams = await ProcessingService.listTeams();
      if (!mounted) return;
      final selected = await showTeamPicker(
        context,
        teams: widget.knownTeams.isEmpty
            ? teams
            : teams
                  .where(
                    (team) =>
                        widget.knownTeams.contains(team.name.toLowerCase()),
                  )
                  .toList(),
        title: 'Team wearing kit ${index + 1}',
        excludeId: _teams[1 - index]?.id,
      );
      if (!mounted || selected == null) return;
      setState(() => _teams[index] = selected);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not load teams. Check Server Settings and try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  List<String> _photos(Map<String, dynamic> candidate) {
    final images = (candidate['sample_images'] as List? ?? const [])
        .whereType<String>()
        .toList();
    final first = candidate['sample_image'];
    if (images.isEmpty && first is String) images.add(first);
    return images
        .map(
          (path) => Uri.parse(
            AppConfig.processingApiBaseUrl,
          ).resolve(path).toString(),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final first = _teams[0];
    final second = _teams[1];
    final candidates = [...widget.candidates]
      ..sort(
        (a, b) => (a['cluster_id'] as int).compareTo(b['cluster_id'] as int),
      );
    if (candidates.length != 2) {
      return const Text('Kit photos are unavailable.');
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var index = 0; index < candidates.length; index++) ...[
          const SizedBox(height: 12),
          KitSampleViewer(
            imageUrls: _photos(candidates[index]),
            kitNumber: index + 1,
          ),
          OutlinedButton(
            onPressed: widget.busy || _picking ? null : () => _pick(index),
            child: Text(
              _teams[index]?.name ?? 'Choose team for kit ${index + 1}',
            ),
          ),
        ],
        FilledButton(
          onPressed: widget.busy || _picking || first == null || second == null
              ? null
              : () => widget.onConfirm(first, second),
          child: Text(
            widget.knownTeams.isEmpty
                ? 'Confirm match teams'
                : 'Confirm kit assignments',
          ),
        ),
      ],
    );
  }
}
