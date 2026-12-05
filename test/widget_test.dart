import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smiunotes_mobile/main.dart';

void main() {
  testWidgets('App opens Home and navigates to Notes and Announcements', (tester) async {
    await tester.pumpWidget(const SmiuNotesApp());

    expect(find.byKey(const Key('home-page')), findsOneWidget);
    expect(find.textContaining('Preview mode:'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-1')));
    await tester.pumpAndSettle();
    expect(find.text('Study Notes'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-2')));
    await tester.pumpAndSettle();
    expect(find.text('Campus Announcements'), findsOneWidget);
  });
  testWidgets('Home has a visible Mentorship entry', (tester) async {
    await tester.pumpWidget(const SmiuNotesApp());

    final home = find.byKey(const Key('home-page'));
    final scrollable = find.descendant(of: home, matching: find.byType(Scrollable));
    await tester.scrollUntilVisible(find.descendant(of: home, matching: find.text('Mentorship')), 200, scrollable: scrollable.first);
    expect(find.descendant(of: home, matching: find.text('Mentorship')), findsOneWidget);
  });

  testWidgets('Bottom navigation opens Mentorship and returns Home', (tester) async {
    await tester.pumpWidget(const SmiuNotesApp());
    await tester.tap(find.byKey(const Key('tab-4')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mentorship-tab')), findsOneWidget);
    await tester.tap(find.byKey(const Key('tab-0')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-page')), findsOneWidget);
  });

  testWidgets('Guest bell opens restricted notifications preview', (tester) async {
    await tester.pumpWidget(const SmiuNotesApp());
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('notifications-auth-required')), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
  });
}
