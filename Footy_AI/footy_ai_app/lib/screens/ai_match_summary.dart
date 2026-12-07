import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/feature_service.dart';
import '../theme.dart';
import '../widgets/match_score_header.dart';
import '../widgets/clip_video_player.dart';
import '../widgets/written_summary_card.dart';

class MatchEvent {
  final Object? id;
  final int? videoIndex;
  final String type;
  final String startTime;
  final String endTime;
  final String title;
  final String? detail;
  final String? clipPath;

  MatchEvent({
    this.id,
    this.videoIndex,
    required this.type,
    required this.startTime,
    required this.endTime,
    required this.title,
    this.detail,
    this.clipPath,
  });

  factory MatchEvent.fromJson(Map<String, dynamic> json) {
    final type = (json['eventType'] ?? json['type'] ?? '').toString();
    // Empty when the server knows no team (events found by the spotting model
    // alone: corners, offsides, some fouls).
    final teamName = (json['teamName'] ?? '').toString();
    // The occurrence row's own player first: it is the event's primary actor
    // (scorer, passer). The event-level fields came from the event's last row
    // on servers before 2026-11-07, i.e. the assister on a goal.
    final jerseyNumber = json['detectedJerseyNo'] ?? json['jerseyNumber'];
    final playerName = json['detectedPlayerName'] ?? json['playerName'];
    final receiverNumber = json['receiverJerseyNo'];
    final receiverName = json['receiverName'];
    final rawStartTime =
        json['startTime'] ?? json['timeSec'] ?? json['time'] ?? '';
    final rawEndTime = json['endTime'] ?? '';

    return MatchEvent(
      id: json['eventId'],
      videoIndex: json['videoIndex'] as int?,
      type: type,
      startTime: rawStartTime.toString(),
      endTime: rawEndTime.toString(),
      title: _eventTitle(
        teamName,
        type,
        jerseyNumber?.toString(),
        playerName?.toString(),
        receiverNumber: receiverNumber?.toString(),
        receiverName: receiverName?.toString(),
      ),
      detail: (json['description'] ?? json['eventName'] ?? json['detail'])
          ?.toString(),
      clipPath:
          (json['clipFileLocation'] ?? json['clip_path'] ?? json['clipPath'])
              ?.toString(),
    );
  }

  /// "#8 Modric", "#8", "Modric", or '' when nothing is known.
  static String _playerLabel(String? jerseyNumber, String? playerName) {
    final number = (jerseyNumber ?? '').trim();
    final name = (playerName ?? '').trim();
    if (number.isEmpty) return name.isEmpty ? '' : _titleCase(name);
    return name.isEmpty ? '#$number' : '#$number ${_titleCase(name)}';
  }

  static String _eventTitle(
    String teamName,
    String type,
    String? jerseyNumber,
    String? playerName, {
    String? receiverNumber,
    String? receiverName,
  }) {
    final team = teamName.trim().isEmpty ? '' : _titleCase(teamName.trim());
    final player = _playerLabel(jerseyNumber, playerName);
    final other = _playerLabel(receiverNumber, receiverName);
    if (type == 'pass' || type == 'cross') {
      // Names appear when features.yaml passer_name is on.
      final what = team.isEmpty ? _sentenceCase(type) : '$team $type';
      if (player.isEmpty && other.isEmpty) return what;
      return '$what: ${player.isEmpty ? 'unknown' : player} → '
          '${other.isEmpty ? 'unknown' : other}';
    }
    if (type == 'goal') {
      final number = (jerseyNumber ?? '').trim();
      final name = (playerName ?? '').trim();
      final scorer = number.isEmpty
          ? ''
          : name.isEmpty
          ? ' — #$number'
          : ' — #$number ${_titleCase(name)}';
      return team.isEmpty ? 'Goal$scorer' : '$team$scorer scored';
    }
    if (type == 'foul') {
      // Fouler and fouled appear when features.yaml fouler_name is on.
      if (player.isEmpty) {
        return team.isEmpty ? 'Foul' : '$team committed a foul';
      }
      final by = team.isEmpty ? 'Foul by $player' : '$team foul by $player';
      return other.isEmpty ? by : '$by on $other';
    }
    if (type == 'yellow_card' || type == 'red_card') {
      final card = type == 'yellow_card' ? 'Yellow card' : 'Red card';
      if (player.isNotEmpty) {
        return team.isEmpty ? '$card: $player' : '$card: $player ($team)';
      }
      return team.isEmpty ? card : '$card for $team';
    }
    // Corners, offsides, free kicks, substitutions and anything newer.
    final label = _sentenceCase(type);
    return team.isEmpty ? label : '$label — $team';
  }

  /// "free_kick" -> "Free kick".
  static String _sentenceCase(String type) {
    final words = type.replaceAll('_', ' ').trim();
    if (words.isEmpty) return 'Event';
    return words[0].toUpperCase() + words.substring(1).toLowerCase();
  }

  static String _titleCase(String value) {
    return value
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1).toLowerCase())
        .join(' ');
  }

  String get timeRange {
    final start = _formatClock(startTime);
    final end = _formatClock(endTime);
    if (end.isEmpty) return start;
    return '$start - $end';
  }

  static String _formatClock(String raw) {
    if (raw.trim().isEmpty) return '';
    final parts = raw.split(':');
    if (parts.length >= 3) {
      final minutes =
          (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
      final seconds = double.tryParse(parts[2])?.floor() ?? 0;
      return '$minutes:${seconds.toString().padLeft(2, '0')}';
    }
    final secondsValue = double.tryParse(raw);
    if (secondsValue != null) {
      final totalSeconds = secondsValue.floor();
      final minutes = totalSeconds ~/ 60;
      final seconds = totalSeconds % 60;
      return '$minutes:${seconds.toString().padLeft(2, '0')}';
    }
    return raw;
  }
}

class AIMatchSummary extends StatefulWidget {
  const AIMatchSummary({
    super.key,
    this.batchId,
    this.batchStatus,
    this.batchSummary,
    this.bottomBar,
    this.queueActions,
    this.onRetryReel,
    this.batchError,
  });

  final String? batchId;
  final String? batchStatus;
  final Map<String, dynamic>? batchSummary;
  final Widget? bottomBar;
  final Widget? queueActions;
  final VoidCallback? onRetryReel;
  final String? batchError;

  @override
  State<AIMatchSummary> createState() => _AIMatchSummaryState();
}

class _AIMatchSummaryState extends State<AIMatchSummary> {
  List<MatchEvent> _events = [];
  String _teamAName = 'Team A';
  String _teamBName = 'Team B';
  int _teamAScore = 0;
  int _teamBScore = 0;
  bool _loaded = false;
  bool _ready = false;
  String? _error;
  String? _matchId;
  String? _reelUrl;
  FeatureFlags? _features;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _loadMatchEvents();
    }
  }

  @override
  void didUpdateWidget(covariant AIMatchSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    final data = widget.batchSummary;
    final features = _features;
    if (data != null && features != null && data != oldWidget.batchSummary) {
      _applySummary(data, features);
    }
  }

  Future<void> _loadMatchEvents() async {
    final args = ModalRoute.of(context)?.settings.arguments;
    _matchId = widget.batchId == null && args is Map
        ? args['matchId']?.toString()
        : null;
    final results = await Future.wait([
      if (_matchId case final id?) ApiService.fetchMatchSummary(id),
      FeatureService.load(),
    ]);
    if (!mounted) return;
    final features = results.last as FeatureFlags;
    final matchData =
        widget.batchSummary ??
        (_matchId == null ? null : results.first as Map<String, dynamic>?);
    setState(() {
      _features = features;
      _error = matchData == null ? 'Could not load the match summary.' : null;
      if (matchData != null) _applySummary(matchData, features);
    });
  }

  void _applySummary(Map<String, dynamic> matchData, FeatureFlags features) {
    final eventsRaw = (matchData['events'] as List<dynamic>?) ?? const [];
    final occurByRaw = (matchData['occurBy'] as List<dynamic>?) ?? const [];
    final teamsRaw = (matchData['teams'] as List<dynamic>?) ?? const [];
    final playRaw = (matchData['play'] as List<dynamic>?) ?? const [];

    final teamNameById = <int, String>{};
    for (final item in teamsRaw) {
      if (item is! Map<String, dynamic>) continue;
      final teamId = (item['teamId'] as num?)?.toInt();
      if (teamId != null) {
        teamNameById[teamId] = (item['teamName'] ?? 'team $teamId').toString();
      }
    }

    final playTeamNameById = <int, String>{};
    for (final item in playRaw) {
      if (item is! Map<String, dynamic>) continue;
      final playId = (item['playId'] as num?)?.toInt();
      final teamId = (item['teamId'] as num?)?.toInt();
      if (playId != null && teamId != null) {
        playTeamNameById[playId] = teamNameById[teamId] ?? 'team $teamId';
      }
    }

    // The other player of a two-player event: a pass's receiver, a foul's
    // fouled player (occurrence role "receiver" / "fouled").
    final receiverByEventId = <dynamic, Map<String, dynamic>>{};
    final primaryByEventId = <dynamic, Map<String, dynamic>>{};
    for (final item in occurByRaw.whereType<Map<String, dynamic>>()) {
      primaryByEventId.putIfAbsent(item['eventId'], () => item);
      if (item['role'] == 'receiver' || item['role'] == 'fouled') {
        receiverByEventId[item['eventId']] = item;
      }
    }

    final events = <MatchEvent>[];
    for (final eventObj in eventsRaw.whereType<Map<String, dynamic>>()) {
      // Which event types are listed comes from the server's features.yaml
      // (FeatureService). Decided at display time, so it applies to matches
      // analysed before a switch changed too.
      final type = (eventObj['eventType'] ?? '').toString().toLowerCase();
      if (!features.shows(type)) continue;
      final primary = primaryByEventId[eventObj['eventId']];
      final playId = (primary?['playId'] as num?)?.toInt();
      final receiver = receiverByEventId[eventObj['eventId']];
      events.add(
        MatchEvent.fromJson({
          ...eventObj,
          ...?primary,
          'teamName':
              playTeamNameById[playId] ??
              primary?['teamName'] ??
              eventObj['teamName'] ??
              '',
          if (receiver != null) ...{
            'receiverJerseyNo': receiver['detectedJerseyNo'],
            'receiverName': receiver['detectedPlayerName'],
          },
        }),
      );
    }

    String teamA = _teamAName;
    String teamB = _teamBName;
    int scoreA = 0;
    int scoreB = 0;

    if (teamsRaw.length >= 2) {
      final firstTeam = teamsRaw[0] as Map<String, dynamic>;
      final secondTeam = teamsRaw[1] as Map<String, dynamic>;
      teamA = (firstTeam['teamName'] ?? 'Team A').toString();
      teamB = (secondTeam['teamName'] ?? 'Team B').toString();
      final firstTeamId = (firstTeam['teamId'] as num?)?.toInt();
      final secondTeamId = (secondTeam['teamId'] as num?)?.toInt();

      for (final row in playRaw) {
        if (row is! Map<String, dynamic>) continue;
        final teamId = (row['teamId'] as num?)?.toInt();
        final score = (row['score'] as num?)?.toInt() ?? 0;
        if (teamId == firstTeamId) scoreA = score;
        if (teamId == secondTeamId) scoreB = score;
      }
    }

    _ready = true;
    _reelUrl = matchData['reelUrl'] as String?;
    _events = events;
    _teamAName = teamA;
    _teamBName = teamB;
    _teamAScore = scoreA;
    _teamBScore = scoreB;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      bottomNavigationBar: widget.bottomBar,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (_error case final error?)
                      TextButton(
                        onPressed: _loadMatchEvents,
                        child: Text('$error Try again'),
                      )
                    else if (!_ready)
                      const LinearProgressIndicator()
                    else ...[
                      _buildCompleteHighlights(),
                      _buildScoreboard(),
                      ?widget.queueActions,
                      if (_features?.isOn('written_summary') == true)
                        if (_matchId case final id?)
                          WrittenSummaryCard(key: ValueKey(id), matchId: id)
                        else if (widget.batchStatus == 'completed' ||
                            widget.batchStatus == 'assembly_failed')
                          WrittenSummaryCard(batchId: widget.batchId),
                      _buildMatchTimeline(),
                    ],
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompleteHighlights() {
    final message = switch (widget.batchStatus) {
      'processing' => 'Available after all videos are processed.',
      'assembling' => 'Building Complete Highlights…',
      'assembly_failed' =>
        widget.batchError ?? 'Could not build Complete Highlights.',
      _ => 'No highlight clips are available.',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Complete Highlights',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (_reelUrl case final url?)
            ClipVideoPlayer(clipPath: url, placeholderHeight: 180)
          else
            Text(message),
          if (widget.batchStatus == 'assembly_failed')
            TextButton(
              onPressed: widget.onRetryReel,
              child: const Text('Retry Complete Highlights'),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _circleButton(
            onPressed: () => Navigator.pop(context),
            child: const Icon(
              Icons.arrow_back_ios_new,
              color: AppColors.textPrimary,
              size: 18,
            ),
          ),
          const Expanded(
            child: Text(
              'AI Match Summary',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Lexend',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          _circleButton(
            child: const Icon(Icons.share, color: AppColors.primary, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _circleButton({VoidCallback? onPressed, required Widget child}) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4),
        ],
      ),
      child: onPressed == null
          ? Center(child: child)
          : IconButton(onPressed: onPressed, icon: child),
    );
  }

  Widget _buildScoreboard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: MatchScoreHeader(
        homeTeam: _teamAName,
        awayTeam: _teamBName,
        homeScore: _teamAScore,
        awayScore: _teamBScore,
        caption: widget.batchStatus == 'processing'
            ? 'Score so far'
            : 'Final score',
      ),
    );
  }

  Widget _buildMatchTimeline() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 12),
            child: Text(
              'MATCH EVENTS',
              style: TextStyle(
                fontFamily: 'Lexend',
                fontSize: 12,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                color: Colors.grey.shade500,
              ),
            ),
          ),
          Material(
            color: AppColors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: Colors.grey.shade100),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: _events.isEmpty
                    ? const [
                        Padding(
                          padding: EdgeInsets.all(8),
                          child: Text('No events available yet.'),
                        ),
                      ]
                    : _events.map(_buildEventTile).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventTile(MatchEvent event) {
    return Container(
      key: event.id == null ? null : ValueKey(event.id),
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade200),
        borderRadius: BorderRadius.circular(10),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        leading: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: _getEventColor(event.type).withValues(alpha: 0.2),
            shape: BoxShape.circle,
          ),
          child: Icon(
            _getEventIcon(event.type),
            color: _getEventColor(event.type),
            size: 16,
          ),
        ),
        title: Text(
          event.title,
          style: const TextStyle(
            fontFamily: 'Lexend',
            fontSize: 14,
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: Text(
          [
            if (event.videoIndex case final number?) 'Video $number',
            if (event.timeRange.isNotEmpty) event.timeRange,
            event.type,
          ].join(' · '),
          style: TextStyle(
            fontFamily: 'Lexend',
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
        children: [
          if ((event.detail ?? '').isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                event.detail!,
                style: TextStyle(
                  fontFamily: 'Lexend',
                  fontSize: 12,
                  color: Colors.grey.shade800,
                ),
              ),
            ),
          if ((event.clipPath ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            ClipVideoPlayer(clipPath: event.clipPath!),
          ],
        ],
      ),
    );
  }

  Color _getEventColor(String type) {
    switch (type) {
      case 'goal':
        return AppColors.primary;
      case 'card':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  IconData _getEventIcon(String type) {
    switch (type) {
      case 'goal':
        return Icons.sports_soccer;
      case 'card':
        return Icons.style_outlined;
      default:
        return Icons.history;
    }
  }
}
