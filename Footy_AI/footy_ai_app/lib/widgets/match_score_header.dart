import 'package:flutter/material.dart';
import '../models/team_crests.dart';
import '../models/team_option.dart';
import '../theme.dart';

class MatchScoreHeader extends StatelessWidget {
  const MatchScoreHeader({
    super.key,
    required this.homeTeam,
    required this.awayTeam,
    this.homeScore,
    this.awayScore,
    this.caption,
    this.compact = false,
  });

  factory MatchScoreHeader.fromMatch(
    Map<String, dynamic> match, {
    String? caption,
    bool compact = true,
  }) {
    final teams = (match['teams'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    final first = teams.isNotEmpty ? teams[0] : const {};
    final second = teams.length > 1 ? teams[1] : const {};
    return MatchScoreHeader(
      homeTeam: (match['homeTeam'] ?? first['teamName'] ?? 'Team unavailable')
          .toString(),
      awayTeam: (match['awayTeam'] ?? second['teamName'] ?? 'Team unavailable')
          .toString(),
      homeScore: int.tryParse('${match['homeScore'] ?? first['score']}'),
      awayScore: int.tryParse('${match['awayScore'] ?? second['score']}'),
      caption: caption,
      compact: compact,
    );
  }

  final String homeTeam;
  final String awayTeam;
  final int? homeScore;
  final int? awayScore;
  final String? caption;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Row(
          children: [
            TeamCrest(name: homeTeam, size: compact ? 44 : 60),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$homeTeam vs $awayTeam',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Lexend',
                      fontSize: compact ? 13 : 16,
                      height: 1.4,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${homeScore ?? '–'}  :  ${awayScore ?? '–'}',
                    semanticsLabel:
                        '${homeScore ?? 'Unknown'} to ${awayScore ?? 'unknown'}',
                    style: TextStyle(
                      fontFamily: 'Lexend',
                      fontSize: compact ? 26 : 36,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  if (caption != null && caption!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      caption!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 12),
            TeamCrest(name: awayTeam, size: compact ? 44 : 60),
          ],
        ),
      ),
    );
  }
}

class TeamCrest extends StatelessWidget {
  const TeamCrest({super.key, required this.name, this.size = 52});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = teamCrestPaths[teamSearchKey(name)];
    final fallback = Stack(
      alignment: Alignment.center,
      children: [
        Icon(Icons.shield_outlined, size: size, color: AppColors.textSecondary),
        Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Text(
            name
                .split(' ')
                .where((word) => word.isNotEmpty)
                .take(3)
                .map((word) => word[0])
                .join()
                .toUpperCase(),
            style: TextStyle(
              fontSize: size * .19,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
    return Semantics(
      label: '$name crest',
      image: true,
      excludeSemantics: true,
      child: SizedBox(
        width: size,
        height: size,
        child: path == null
            ? fallback
            : Image.network(
                Uri.https(
                  'raw.githubusercontent.com',
                  '/luukhopman/football-logos/$crestCatalogRevision/$path',
                ).toString(),
                fit: BoxFit.contain,
                errorBuilder: (_, error, stack) => fallback,
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : fallback,
              ),
      ),
    );
  }
}
