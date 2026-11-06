import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:footy_ai_app/models/team_option.dart';
import 'package:footy_ai_app/widgets/kit_sample_viewer.dart';
import 'package:footy_ai_app/widgets/team_picker_sheet.dart';

const _teams = [
  TeamOption(id: 1, name: 'Atletico Madrid', shortCode: 'ATM', aliases: ['atleti']),
  TeamOption(id: 2, name: 'Real Madrid', shortCode: 'RMA'),
  TeamOption(id: 3, name: 'Manchester United', shortCode: 'MUN', aliases: ['man utd']),
  TeamOption(id: 4, name: 'Deportivo La Coruña'),
  TeamOption(id: 5, name: '1. FC Köln', shortCode: 'KOE'),
];

List<String> _names(List<TeamOption> teams) => [for (final t in teams) t.name];

void main() {
  group('matchTeams', () {
    test('an empty search lists every team alphabetically', () {
      expect(_names(matchTeams(_teams, '')), [
        '1. FC Köln',
        'Atletico Madrid',
        'Deportivo La Coruña',
        'Manchester United',
        'Real Madrid',
      ]);
    });

    test('a name prefix ranks before a word inside another name', () {
      expect(_names(matchTeams(_teams, 'real')), ['Real Madrid']);
      expect(_names(matchTeams(_teams, 'madrid')), ['Atletico Madrid', 'Real Madrid']);
    });

    test('codes, aliases, missing spaces and accents all find the team', () {
      expect(_names(matchTeams(_teams, 'MUN')), ['Manchester United']);
      expect(_names(matchTeams(_teams, 'man utd')), ['Manchester United']);
      expect(_names(matchTeams(_teams, 'atleti')), ['Atletico Madrid']);
      expect(_names(matchTeams(_teams, 'realmadrid')), ['Real Madrid']);
      expect(_names(matchTeams(_teams, 'coruna')), ['Deportivo La Coruña']);
      expect(_names(matchTeams(_teams, 'koln')), ['1. FC Köln']);
    });

    test('the team already picked for the other kit is left out', () {
      expect(_names(matchTeams(_teams, 'madrid', excludeId: 2)), ['Atletico Madrid']);
    });

    test('a search nothing matches returns no teams', () {
      expect(matchTeams(_teams, 'egypt'), isEmpty);
    });
  });

  group('TeamPickerSheet', () {
    Future<TeamOption?> openAndPick(
      WidgetTester tester,
      Future<void> Function() interact, {
      int? excludeId,
    }) async {
      TeamOption? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  picked = await showTeamPicker(
                    context,
                    teams: _teams,
                    title: 'Team wearing kit 1',
                    excludeId: excludeId,
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await interact();
      await tester.pumpAndSettle();
      return picked;
    }

    testWidgets('typing filters the list and tapping returns the team', (tester) async {
      final picked = await openAndPick(tester, () async {
        await tester.enterText(find.byKey(const ValueKey('team-search')), 'atl');
        await tester.pump();
        expect(find.byKey(const ValueKey('team-option-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('team-option-2')), findsNothing);
        await tester.tap(find.byKey(const ValueKey('team-option-1')));
      });
      expect(picked, _teams[0]);
    });

    testWidgets('the other kit\'s team is not offered', (tester) async {
      await openAndPick(tester, () async {
        await tester.enterText(find.byKey(const ValueKey('team-search')), 'madrid');
        await tester.pump();
        expect(find.byKey(const ValueKey('team-option-1')), findsOneWidget);
        expect(find.byKey(const ValueKey('team-option-2')), findsNothing);
      }, excludeId: 2);
    });

    testWidgets('a search with no match says so and nothing is picked', (tester) async {
      final picked = await openAndPick(tester, () async {
        await tester.enterText(find.byKey(const ValueKey('team-search')), 'egypt');
        await tester.pump();
        expect(find.textContaining('No team in the database matches'), findsOneWidget);
        await tester.testTextInput.receiveAction(TextInputAction.search);
      });
      expect(picked, isNull);
    });
  });

  group('KitSampleViewer', () {
    testWidgets('"Another player" steps through the images and wraps', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: KitSampleViewer(
              kitNumber: 2,
              imageUrls: ['http://x/a.jpg', 'http://x/b.jpg', 'http://x/c.jpg'],
            ),
          ),
        ),
      );
      expect(find.text('1 / 3'), findsOneWidget);
      final button = find.byKey(const ValueKey('another-player-2'));
      await tester.tap(button);
      await tester.pump();
      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.byKey(const ValueKey('http://x/b.jpg')), findsOneWidget);
      await tester.tap(button);
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.byKey(const ValueKey('http://x/a.jpg')), findsOneWidget);
    });

    testWidgets('a single image shows no button', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: KitSampleViewer(kitNumber: 1, imageUrls: ['http://x/a.jpg']),
          ),
        ),
      );
      expect(find.byKey(const ValueKey('another-player-1')), findsNothing);
      expect(find.text('Another player'), findsNothing);
    });
  });
}
