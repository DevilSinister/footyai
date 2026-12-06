import 'dart:async';

import 'package:flutter/material.dart';
import '../theme.dart';

/// Activity is independent of the server percentage. Only server detections
/// may claim a goal or name a scoring team.
class AnalysisProgress extends StatefulWidget {
  const AnalysisProgress({
    super.key,
    required this.status,
    required this.progress,
    this.detections = const [],
    this.connected = true,
    this.compact = false,
  });

  final String status;
  final double progress;
  final List<Map<String, dynamic>> detections;
  final bool connected;
  final bool compact;

  @override
  State<AnalysisProgress> createState() => _AnalysisProgressState();
}

class _AnalysisProgressState extends State<AnalysisProgress>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion;
  Timer? _timer;
  int _step = 0;
  static const _activities = [
    ('Detecting players', Icons.groups_outlined),
    ('Tracking the ball', Icons.sports_soccer),
    ('Following the action', Icons.route_outlined),
    ('Finding match moments', Icons.flag_outlined),
  ];

  bool get _active =>
      widget.connected &&
      ![
        'failed',
        'completed',
        'awaiting_team_confirmation',
      ].contains(widget.status);

  @override
  void initState() {
    super.initState();
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _timer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (_active &&
          widget.status == 'processing' &&
          _step < _activities.length - 1) {
        setState(() => _step++);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(AnalysisProgress oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.status == 'failed' && widget.status != 'failed') _step = 0;
    _syncMotion();
  }

  void _syncMotion() {
    if (_active && !MediaQuery.disableAnimationsOf(context)) {
      if (!_motion.isAnimating) _motion.repeat();
    } else {
      _motion.stop();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final done = widget.status == 'completed';
    final failed = widget.status == 'failed';
    final preparing = widget.status != 'processing';
    final percent = widget.progress.clamp(0.0, done ? 100.0 : 99.0);
    final heading = failed
        ? 'Analysis paused'
        : !widget.connected
        ? 'Reconnecting…'
        : done
        ? 'Your highlights are ready'
        : 'The match is taking shape';
    final entries = <(String, IconData)>[
      ('Video received', Icons.check_rounded),
      if (preparing && !done && !failed)
        ('Getting your match ready', Icons.hourglass_empty_rounded)
      else
        ..._activities.take(_step + 1),
      for (final detection in widget.detections)
        (detection['label'].toString(), Icons.sports_soccer),
      if (widget.detections.isNotEmpty && !done)
        ('Preparing highlights', Icons.movie_outlined),
      if (done) ('Analysis complete', Icons.check_rounded),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.compact) ...[
          const SizedBox(height: 32),
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Icon(
              Icons.sports_soccer,
              size: 48,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 28),
          Text(
            heading,
            style: const TextStyle(
              fontFamily: 'Lexend',
              fontSize: 32,
              fontWeight: FontWeight.w800,
              height: 1.15,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'From the first touch to the big moments.',
            style: TextStyle(color: AppColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 36),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                done
                    ? 'Analysis complete'
                    : !widget.connected
                    ? 'Waiting for connection'
                    : failed
                    ? 'Needs your attention'
                    : 'Analyzing your match',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '${percent.round()}%',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Semantics(
          label: 'Match analysis progress',
          value: '${percent.round()} percent',
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 8,
              child: LayoutBuilder(
                builder: (context, bounds) {
                  return Stack(
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: percent / 100),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 800),
                        builder: (context, value, _) => LinearProgressIndicator(
                          value: value,
                          minHeight: 8,
                          color: AppColors.primary,
                          backgroundColor: AppColors.primary.withValues(
                            alpha: 0.12,
                          ),
                        ),
                      ),
                      if (_active && !MediaQuery.disableAnimationsOf(context))
                        AnimatedBuilder(
                          animation: _motion,
                          builder: (context, _) => PositionedDirectional(
                            start: (bounds.maxWidth + 64) * _motion.value - 64,
                            child: Container(
                              width: 64,
                              height: 8,
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(
                                  alpha: 0.35,
                                ),
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),
        for (final (index, entry) in entries.indexed)
          _timelineRow(entry, latest: index == entries.length - 1, done: done),
        if (!widget.compact) ...[
          const SizedBox(height: 20),
          const Text(
            'Your highlights will open when analysis is complete.',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ],
    );
  }

  Widget _timelineRow(
    (String, IconData) entry, {
    required bool latest,
    required bool done,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 32,
          child: Column(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: latest
                      ? AppColors.primary
                      : AppColors.primary.withValues(alpha: 0.10),
                ),
                child: Icon(
                  entry.$2,
                  size: 16,
                  color: latest
                      ? AppColors.textPrimary
                      : AppColors.textSecondary,
                ),
              ),
              if (!latest)
                Container(
                  width: 1,
                  height: 24,
                  color: AppColors.primary.withValues(alpha: 0.22),
                ),
            ],
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsetsDirectional.only(top: 5, bottom: 20),
            child: Text(
              entry.$1,
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                fontWeight: latest ? FontWeight.w700 : FontWeight.w400,
                color: latest ? AppColors.textPrimary : AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
