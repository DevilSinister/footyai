import 'dart:async';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/session_service.dart';
import '../theme.dart';

List<Map<String, dynamic>> sortMatchHistoryNewestFirst(
  Iterable<Map<String, dynamic>> matches,
) {
  final sorted = List<Map<String, dynamic>>.from(matches);
  sorted.sort((left, right) {
    final leftDate = DateTime.tryParse((left['matchDate'] ?? '').toString());
    final rightDate = DateTime.tryParse((right['matchDate'] ?? '').toString());
    final dateOrder = (rightDate ?? DateTime.fromMillisecondsSinceEpoch(0))
        .compareTo(leftDate ?? DateTime.fromMillisecondsSinceEpoch(0));
    if (dateOrder != 0) return dateOrder;

    final leftId = int.tryParse((left['matchId'] ?? '').toString()) ?? -1;
    final rightId = int.tryParse((right['matchId'] ?? '').toString()) ?? -1;
    return rightId.compareTo(leftId);
  });
  return sorted;
}

String matchScoreline(Map<String, dynamic> match) {
  final teams = (match['teams'] as List<dynamic>?) ?? const [];
  final first = teams.isNotEmpty && teams.first is Map<String, dynamic>
      ? teams.first as Map<String, dynamic>
      : const <String, dynamic>{};
  final second = teams.length > 1 && teams[1] is Map<String, dynamic>
      ? teams[1] as Map<String, dynamic>
      : const <String, dynamic>{};

  final homeTeam = (match['homeTeam'] ?? first['teamName'])?.toString().trim();
  final awayTeam = (match['awayTeam'] ?? second['teamName'])?.toString().trim();
  final homeScore = int.tryParse(
    (match['homeScore'] ?? first['score'] ?? '').toString(),
  );
  final awayScore = int.tryParse(
    (match['awayScore'] ?? second['score'] ?? '').toString(),
  );

  if (homeTeam != null &&
      homeTeam.isNotEmpty &&
      awayTeam != null &&
      awayTeam.isNotEmpty &&
      homeScore != null &&
      awayScore != null) {
    return '$homeTeam $homeScore - $awayScore $awayTeam';
  }
  return 'Match #${match['matchId'] ?? '—'}';
}

class AIPredictionsScreen extends StatefulWidget {
  const AIPredictionsScreen({super.key});

  @override
  State<AIPredictionsScreen> createState() => _AIPredictionsScreenState();
}

class _AIPredictionsScreenState extends State<AIPredictionsScreen> {
  Future<List<Map<String, dynamic>>>? _matchesFuture;
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _refresh();
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _refresh(),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    setState(() {
      _matchesFuture = _loadMatches();
    });
  }

  Future<List<Map<String, dynamic>>> _loadMatches() async {
    final userId = await SessionService.getUserId();
    final matches = await ApiService.fetchRecentMatches(userId: userId);
    return sortMatchHistoryNewestFirst(matches);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(
        title: const Text(
          'AI Predictions',
          style: TextStyle(fontFamily: 'Lexend', fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppColors.backgroundLight,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _matchesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }
          if (snapshot.hasError) {
            return _buildRetry('Failed to load matches');
          }
          final matches = snapshot.data ?? const [];
          if (matches.isEmpty) {
            return _buildRetry('No uploaded matches found');
          }

          final sections = _groupByDate(matches).entries.toList();

          return RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async => _refresh(),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: sections.length,
              itemBuilder: (context, i) {
                final section = sections[i];
                return _buildDateSection(section.key, section.value);
              },
            ),
          );
        },
      ),
    );
  }

  Map<String, List<Map<String, dynamic>>> _groupByDate(
    List<Map<String, dynamic>> matches,
  ) {
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final m in matches) {
      final raw = (m['matchDate'] ?? '').toString();
      final dt = DateTime.tryParse(raw)?.toLocal();
      final key = dt == null ? 'Unknown Date' : _formatDateHeader(dt);
      grouped.putIfAbsent(key, () => []).add(m);
    }
    return grouped;
  }

  Widget _buildDateSection(String dateKey, List<Map<String, dynamic>> matches) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              dateKey,
              style: TextStyle(
                fontFamily: 'Lexend',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade700,
              ),
            ),
          ),
          ...matches.map(_buildMatchTile),
        ],
      ),
    );
  }

  Widget _buildMatchTile(Map<String, dynamic> match) {
    final matchId = match['matchId'];
    final location = (match['location'] ?? 'Unknown').toString();
    final matchDateRaw = (match['matchDate'] ?? '').toString();
    final date = DateTime.tryParse(matchDateRaw)?.toLocal();
    final dateText = date == null ? matchDateRaw : _formatShortDate(date);
    final scoreline = matchScoreline(match);

    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.pushNamed(
              context,
              '/summary',
              arguments: {'matchId': matchId},
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.sports_soccer,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scoreline,
                        style: const TextStyle(
                          fontFamily: 'Lexend',
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        location,
                        style: TextStyle(
                          fontFamily: 'Lexend',
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateText,
                        style: TextStyle(
                          fontFamily: 'Lexend',
                          fontSize: 11,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: AppColors.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRetry(String text) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            text,
            style: const TextStyle(fontFamily: 'Lexend', fontSize: 14),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _refresh,
            child: const Text(
              'Retry',
              style: TextStyle(color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateHeader(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatShortDate(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final suffix = date.hour >= 12 ? 'PM' : 'AM';
    return '${_formatDateHeader(date)} • $hour:$minute $suffix';
  }
}
