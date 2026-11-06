import 'dart:async';

import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../models/team_option.dart';
import '../services/processing_service.dart';
import '../theme.dart';
import '../widgets/kit_sample_viewer.dart';
import '../widgets/team_picker_sheet.dart';

class AIProcessingScreen extends StatefulWidget {
  const AIProcessingScreen({super.key});

  @override
  State<AIProcessingScreen> createState() => _AIProcessingScreenState();
}

class _AIProcessingScreenState extends State<AIProcessingScreen> {
  Timer? _pollTimer;
  String _status = 'queued';
  String _stage = 'Preparing upload';
  int _progressPercent = 0;
  String? _jobId;
  String? _error;
  List<Map<String, dynamic>> _teamCandidates = const [];
  // Picked from the database list (index 0 = kit 1), never typed.
  final List<TeamOption?> _selectedTeams = [null, null];
  bool _openingPicker = false;
  bool _isConfirming = false;
  bool _pollingStarted = false;
  bool _pollInFlight = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    _jobId ??= args?['jobId'] as String?;
    // didChangeDependencies can fire more than once; from here on the timer is
    // owned by _startPolling/_stopPolling.
    if (_jobId != null && !_pollingStarted) {
      _pollingStarted = true;
      _startPolling();
      // Fetched while the server samples the kits, so the list is ready.
      ProcessingService.listTeams().ignore();
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _poll());
    _poll();
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    // Must be nulled, not merely cancelled. Leaving a dead Timer here is what
    // made the restart after team confirmation a no-op, freezing the bar at 15%
    // and never reaching the 'completed' branch that opens the summary.
    _pollTimer = null;
  }

  Future<void> _poll() async {
    final jobId = _jobId;
    if (jobId == null || _isConfirming || _pollInFlight) return;
    _pollInFlight = true;
    try {
      final statusData = await ProcessingService.getStatus(jobId);
      if (!mounted) return;
      if (statusData == null) {
        setState(
          () => _error =
              ProcessingService.lastError ??
              'Unable to reach the processing server.',
        );
        return;
      }

      final status = (statusData['status'] ?? '').toString();
      final candidates =
          (statusData['team_candidates'] as List<dynamic>? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
      // Parsed leniently: a hard `as num?` cast threw inside the setState
      // closure whenever the server sent the percentage as a string, which
      // skipped the rebuild and silently killed the rest of this method.
      final progress = num.tryParse(
        statusData['progress_percent']?.toString() ?? '',
      );
      setState(() {
        _status = status;
        _stage = (statusData['stage'] ?? _stage).toString();
        _progressPercent = (progress?.toInt() ?? _progressPercent).clamp(
          0,
          100,
        );
        _error = statusData['error']?.toString();
        _teamCandidates = candidates;
      });

      if (status == 'awaiting_team_confirmation' || status == 'failed') {
        _stopPolling();
        return;
      }
      if (status == 'completed') {
        _stopPolling();
        final resultData = await ProcessingService.getResult(jobId);
        if (!mounted) return;
        final result = resultData?['result'] as Map<String, dynamic>?;
        final dbResponse = result?['db_response'] as Map<String, dynamic>?;
        final matchId = dbResponse?['matchId'] ?? result?['match_id'];
        if (matchId == null) {
          setState(
            () => _error =
                'Analysis finished but no match id came back. Open it from the match list.',
          );
          return;
        }
        Navigator.pushReplacementNamed(
          context,
          '/summary',
          arguments: {'matchId': matchId},
        );
      }
    } finally {
      _pollInFlight = false;
    }
  }

  Future<void> _pickTeam(int index) async {
    if (_openingPicker) return;
    _openingPicker = true;
    try {
      List<TeamOption> teams;
      try {
        teams = await ProcessingService.listTeams();
      } catch (error) {
        if (!mounted) return;
        setState(
          () => _error =
              'The team list could not be loaded. Check the server connection and try again.',
        );
        return;
      }
      if (!mounted) return;
      final other = _selectedTeams[1 - index];
      final picked = await showTeamPicker(
        context,
        teams: teams,
        title: 'Team wearing kit ${index + 1}',
        excludeId: other?.id,
      );
      if (!mounted || picked == null) return;
      setState(() {
        _selectedTeams[index] = picked;
        _error = null;
      });
    } finally {
      _openingPicker = false;
    }
  }

  Future<void> _confirmTeams() async {
    final first = _selectedTeams[0];
    final second = _selectedTeams[1];
    if (first == null || second == null) {
      setState(
        () => _error =
            'Choose the team for kit ${first == null ? 1 : 2} from the list.',
      );
      return;
    }
    if (first.id == second.id) {
      setState(() => _error = 'Choose a different team for each kit.');
      return;
    }
    final jobId = _jobId;
    if (jobId == null) return;
    setState(() {
      _isConfirming = true;
      _error = null;
    });
    final confirmed = await ProcessingService.confirmTeams(
      jobId: jobId,
      team1: first,
      team2: second,
    );
    if (!mounted) return;
    setState(() => _isConfirming = false);
    if (!confirmed) {
      setState(
        () => _error =
            ProcessingService.lastError ?? 'Unable to confirm the teams.',
      );
      return;
    }
    setState(() {
      _status = 'queued';
      _stage = 'Team names confirmed';
      _progressPercent = 14;
    });
    _startPolling();
  }

  /// Every player image of a kit; older servers send only `sample_image`.
  List<String> _imageUrls(Map<String, dynamic> candidate) {
    final paths = (candidate['sample_images'] as List<dynamic>? ?? const [])
        .map((path) => path.toString())
        .where((path) => path.isNotEmpty)
        .toList();
    if (paths.isEmpty) {
      final single = candidate['sample_image']?.toString() ?? '';
      if (single.isNotEmpty) paths.add(single);
    }
    return [
      for (final path in paths)
        path.startsWith('http')
            ? path
            : '${AppConfig.processingApiBaseUrl}$path',
    ];
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final waitingForNames = _status == 'awaiting_team_confirmation';
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: Text(waitingForNames ? 'Name the teams' : 'Match analysis'),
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
                Text(
                  waitingForNames ? 'Which team is each kit?' : _stage,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  waitingForNames
                      ? 'Pick each team from the list using the player images. If both images show the same team, tap "Another player" on the wrong one until it shows the other kit.'
                      : 'Your video is being analyzed. This page will update as each stage completes.',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 24),
                if (!waitingForNames) ...[
                  LinearProgressIndicator(value: _progressPercent / 100),
                  const SizedBox(height: 10),
                  Text(
                    '$_progressPercent% · $_status',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ] else ...[
                  _candidateInput(0),
                  const SizedBox(height: 20),
                  _candidateInput(1),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _isConfirming ? null : _confirmTeams,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(54),
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.black,
                    ),
                    child: Text(
                      _isConfirming
                          ? 'Confirming…'
                          : 'Confirm teams and start analysis',
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 20),
                  Text(
                    _error!,
                    style: const TextStyle(color: Colors.red, height: 1.4),
                  ),
                  if (_status == 'failed')
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Choose another video'),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _candidateInput(int index) {
    final candidate = index < _teamCandidates.length
        ? _teamCandidates[index]
        : null;
    final kit = index + 1;
    final selected = _selectedTeams[index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (candidate != null)
          KitSampleViewer(
            // A new job's images must start again at the first one.
            key: ValueKey('kit-$kit-${_jobId ?? ''}'),
            imageUrls: _imageUrls(candidate),
            kitNumber: kit,
          ),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          label: selected == null
              ? 'Choose the team wearing kit $kit'
              : 'Kit $kit is ${selected.name}. Change team',
          excludeSemantics: true,
          child: InkWell(
            key: ValueKey('pick-team-$kit'),
            onTap: _isConfirming ? null : () => _pickTeam(index),
            borderRadius: BorderRadius.circular(4),
            child: InputDecorator(
              isEmpty: selected == null,
              decoration: InputDecoration(
                labelText: 'Team · kit $kit',
                hintText: 'Search teams, e.g. Liverpool',
                border: const OutlineInputBorder(),
                enabledBorder: selected == null
                    ? null
                    : const OutlineInputBorder(
                        borderSide: BorderSide(
                          color: AppColors.primary,
                          width: 2,
                        ),
                      ),
                suffixIcon: Icon(
                  selected == null ? Icons.search : Icons.check_circle,
                  color: selected == null
                      ? AppColors.textSecondary
                      : AppColors.primary,
                ),
              ),
              child: selected == null
                  ? null
                  : Row(
                      children: [
                        Expanded(
                          child: Text(
                            selected.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (selected.shortCode != null)
                          Text(
                            selected.shortCode!,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
