import 'package:flutter/material.dart';

import '../models/team_option.dart';
import '../theme.dart';

/// Opens the searchable team list and returns the team the user tapped.
Future<TeamOption?> showTeamPicker(
  BuildContext context, {
  required List<TeamOption> teams,
  required String title,
  int? excludeId,
}) {
  return showModalBottomSheet<TeamOption>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) =>
        TeamPickerSheet(teams: teams, title: title, excludeId: excludeId),
  );
}

/// A search box over the database teams. Only listed teams can be chosen,
/// so no new spelling of a club ever reaches the database.
class TeamPickerSheet extends StatefulWidget {
  const TeamPickerSheet({
    super.key,
    required this.teams,
    required this.title,
    this.excludeId,
  });

  final List<TeamOption> teams;
  final String title;
  final int? excludeId;

  @override
  State<TeamPickerSheet> createState() => _TeamPickerSheetState();
}

class _TeamPickerSheetState extends State<TeamPickerSheet> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = matchTeams(
      widget.teams,
      _query.text,
      excludeId: widget.excludeId,
    );
    return FractionallySizedBox(
      heightFactor: 0.88,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                key: const ValueKey('team-search'),
                controller: _query,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (matches.isNotEmpty) Navigator.pop(context, matches.first);
                },
                decoration: InputDecoration(
                  hintText: 'Search teams, e.g. Liverpool',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _query.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(_query.clear),
                        ),
                  border: const OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: matches.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        widget.teams.isEmpty
                            ? 'No teams are in the database yet.'
                            : 'No team in the database matches "${_query.text.trim()}".',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    )
                  : ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: matches.length,
                      itemBuilder: (context, index) {
                        final team = matches[index];
                        return ListTile(
                          key: ValueKey('team-option-${team.id}'),
                          minTileHeight: 52,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                          ),
                          title: Text(team.name),
                          trailing: team.shortCode == null
                              ? null
                              : Text(
                                  team.shortCode!,
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                          onTap: () => Navigator.pop(context, team),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
