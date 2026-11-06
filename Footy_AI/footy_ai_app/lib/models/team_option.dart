/// A team the user can pick on the team-confirmation screen.
///
/// The list comes from the backend's `GET /api/teams` (teams with a named
/// squad in the database), so a team is picked, never typed and misspelt.
class TeamOption {
  const TeamOption({
    required this.id,
    required this.name,
    this.shortCode,
    this.aliases = const [],
  });

  final int id;
  final String name;
  final String? shortCode;
  final List<String> aliases;

  factory TeamOption.fromJson(Map<String, dynamic> json) => TeamOption(
    id: (json['team_id'] as num).toInt(),
    name: json['team_name'].toString(),
    shortCode: json['short_code']?.toString(),
    aliases: (json['aliases'] as List<dynamic>? ?? const [])
        .map((alias) => alias.toString())
        .toList(),
  );

  @override
  bool operator ==(Object other) => other is TeamOption && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

const Map<String, String> _folded = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ă': 'a', 'ą': 'a',
  'ç': 'c', 'ć': 'c', 'č': 'c',
  'ď': 'd', 'đ': 'd',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ę': 'e', 'ě': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
  'ł': 'l',
  'ñ': 'n', 'ń': 'n', 'ň': 'n',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ő': 'o',
  'ř': 'r',
  'ś': 's', 'š': 's', 'ș': 's', 'ş': 's', 'ß': 'ss',
  'ț': 't', 'ţ': 't', 'ť': 't',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ů': 'u', 'ű': 'u',
  'ý': 'y', 'ÿ': 'y',
  'ź': 'z', 'ż': 'z', 'ž': 'z',
};

final RegExp _alphanumeric = RegExp(r'^[a-z0-9]+$');

/// Lower case, accents folded, every run of other characters one space.
String teamSearchKey(String? value) {
  final buffer = StringBuffer();
  for (final rune in (value ?? '').toLowerCase().runes) {
    final char = String.fromCharCode(rune);
    final folded = _folded[char] ?? char;
    buffer.write(_alphanumeric.hasMatch(folded) ? folded : ' ');
  }
  return buffer.toString().trim().replaceAll(RegExp(r' +'), ' ');
}

/// Teams matching [query], best first; [excludeId] (the other kit's team) is left out.
///
/// Name prefix first, then a word or code or alias prefix, then anywhere.
/// Spaces are optional, so "realmadrid" finds Real Madrid.
List<TeamOption> matchTeams(
  List<TeamOption> teams,
  String query, {
  int? excludeId,
}) {
  final key = teamSearchKey(query);
  final compactKey = key.replaceAll(' ', '');
  final ranked = <(int, TeamOption)>[];
  for (final team in teams) {
    if (team.id == excludeId) continue;
    if (key.isEmpty) {
      ranked.add((2, team));
      continue;
    }
    final name = teamSearchKey(team.name);
    final spellings = [
      name,
      teamSearchKey(team.shortCode),
      ...team.aliases.map(teamSearchKey),
    ].where((spelling) => spelling.isNotEmpty).toList();
    final compact = spellings.map((s) => s.replaceAll(' ', '')).toList();
    if (name.startsWith(key) || name.replaceAll(' ', '').startsWith(compactKey)) {
      ranked.add((0, team));
    } else if (spellings.any(
      (s) => s.startsWith(key) || s.split(' ').any((word) => word.startsWith(key)),
    )) {
      ranked.add((1, team));
    } else if (compact.any((s) => s.contains(compactKey))) {
      ranked.add((2, team));
    }
  }
  ranked.sort((a, b) {
    final byRank = a.$1.compareTo(b.$1);
    return byRank != 0 ? byRank : a.$2.name.toLowerCase().compareTo(b.$2.name.toLowerCase());
  });
  return [for (final entry in ranked) entry.$2];
}
