import 'dart:async';

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../models/team_option.dart';
import '../services/processing_service.dart';
import '../theme.dart';
import '../widgets/clip_video_player.dart';
import '../widgets/kit_sample_viewer.dart';
import '../widgets/team_picker_sheet.dart';
import '../widgets/analysis_progress.dart';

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
      if (!mounted) return;
      setState(() {
        _batch = batch;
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

  @override
  Widget build(BuildContext context) {
    final batch = _batch;
    final chunks = (batch?['chunks'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final included = chunks.where((chunk) => chunk['excluded'] != true);
    final complete = included.where((chunk) => chunk['status'] == 'completed');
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
                if (_error != null) ...[
                  Text(_error!),
                  TextButton(onPressed: _load, child: const Text('Try again')),
                ],
                if (batch == null && _error == null)
                  const Center(child: CircularProgressIndicator()),
                if (batch != null) ...[
                  Text(
                    '${complete.length} of ${included.length} videos analyzed',
                  ),
                  const SizedBox(height: 12),
                  _reelCard(batch, chunks),
                  for (final chunk in chunks)
                    _chunkCard(chunk, canExclude: included.length > 1),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _reelCard(
    Map<String, dynamic> batch,
    List<Map<String, dynamic>> chunks,
  ) {
    final status = batch['status'];
    final url = batch['reel_url'] as String?;
    final names = {
      for (final chunk in chunks) chunk['chunk_id']: chunk['name'],
    };
    final order = (batch['order'] as List? ?? const [])
        .map((id) => names[id])
        .whereType<String>();
    final message = switch (status) {
      'completed' => 'No highlight clips were produced.',
      'assembling' => 'Building your combined highlight…',
      'assembly_failed' =>
        batch['error']?.toString() ?? 'Highlight assembly failed.',
      _ => 'The reel appears after all included videos finish.',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Combined highlight',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            if (url != null) ClipVideoPlayer(clipPath: url) else Text(message),
            if (status == 'assembly_failed')
              TextButton(
                onPressed: _acting ? null : () => _act('retry-highlight'),
                child: const Text('Retry combined highlight'),
              ),
            if (order.isNotEmpty) ...[
              const SizedBox(height: 8),
              const Text('Playback order'),
              for (final (index, name) in order.indexed)
                Text('${index + 1}. $name'),
            ] else if (status == 'processing')
              const Text(
                'Readable match clocks come first. Other videos keep their upload order.',
              ),
          ],
        ),
      ),
    );
  }

  Widget _chunkCard(Map<String, dynamic> chunk, {required bool canExclude}) {
    final id = chunk['chunk_id'] as String;
    final status = chunk['status'];
    final excluded = chunk['excluded'] == true;
    final clock = (chunk['clock'] as Map?)?['label'];
    final progress =
        num.tryParse('${chunk['progress_percent']}')?.toDouble() ?? 0;
    final scores = (chunk['score_sheet'] as List? ?? const [])
        .whereType<Map>()
        .map((team) => '${team['team_name']} ${team['score']}')
        .join(' · ');
    return Padding(
      key: ValueKey(id),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              chunk['name'] as String,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (excluded) const Text('Excluded'),
            if (!excluded && status == 'awaiting_team_confirmation')
              const Text('Choose the teams to continue'),
            if (!excluded && (clock != null || status == 'completed'))
              Text(clock != null ? 'Match clock $clock' : 'Using upload order'),
            if (!excluded &&
                status != 'failed' &&
                status != 'completed' &&
                status != 'awaiting_team_confirmation') ...[
              const SizedBox(height: 16),
              AnalysisProgress(
                status: status.toString(),
                progress: progress,
                compact: true,
                connected: _error == null,
                detections: (chunk['detections'] as List? ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList(),
              ),
            ],
            if (!excluded && status == 'awaiting_team_confirmation')
              _BatchTeamConfirmation(
                busy: _acting,
                candidates: (chunk['team_candidates'] as List? ?? const [])
                    .whereType<Map<String, dynamic>>()
                    .toList(),
                onConfirm: (first, second) => _act(
                  'chunks/$id/teams',
                  body: {'team_1_id': first.id, 'team_2_id': second.id},
                ),
              ),
            if (!excluded && status == 'failed') ...[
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
            if (status == 'completed') ...[
              if (scores.isNotEmpty) Text(scores),
              TextButton(
                onPressed: () => Navigator.pushNamed(
                  context,
                  '/summary',
                  arguments: {'matchId': chunk['match_id']},
                ),
                child: const Text('Open video results'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BatchTeamConfirmation extends StatefulWidget {
  const _BatchTeamConfirmation({
    required this.candidates,
    required this.onConfirm,
    required this.busy,
  });

  final List<Map<String, dynamic>> candidates;
  final Future<void> Function(TeamOption, TeamOption) onConfirm;
  final bool busy;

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
        teams: teams,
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
          child: const Text('Confirm teams for this video'),
        ),
      ],
    );
  }
}
