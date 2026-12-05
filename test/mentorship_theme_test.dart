import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:smiunotes_mobile/screens/mentorship_page.dart';
import 'package:smiunotes_mobile/screens/support_dashboard_page.dart';
import 'package:smiunotes_mobile/services/contributors_api.dart';
import 'package:smiunotes_mobile/services/native_student_forms_api.dart';

class _MentorshipApi extends NativeStudentFormsApi {
  const _MentorshipApi() : super(baseUrl: '', tokenProvider: null);

  @override
  Future<Map<String, dynamic>> loadMentorship() async => {
    'topics': ['Study planning'],
    'slots': [],
    'sessions': [],
  };
}

void main() {
  testWidgets('Mentorship displays topics from the server in both themes', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        themeAnimationDuration: Duration.zero,
        home: const MentorshipPage(api: _MentorshipApi()),
      ));
      await tester.pumpAndSettle();
      final heading = find.text('Available sessions');
      expect(Theme.of(tester.element(heading)).brightness, brightness);
      if (brightness == Brightness.dark) {
        await tester.tap(find.byType(DropdownButton<String>));
        await tester.pumpAndSettle();
        expect(find.text('Study planning'), findsOneWidget);
        await tester.tap(find.text('Study planning'));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Support tab text follows the app theme after switching', (tester) async {
    final page = Scaffold(body: SupportDashboardPage(
      onOpenContributors: () {},
      onOpenSupport: () {},
      api: const ContributorsApi(baseUrl: ''),
    ));
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(brightness: brightness),
        themeAnimationDuration: Duration.zero,
        home: page,
      ));
      await tester.pump();
      final tab = find.text('Contributors');
      final colors = Theme.of(tester.element(tab)).colorScheme;
      expect(colors.brightness, brightness);
      expect(tester.widget<Text>(tab).style?.color, colors.onPrimaryContainer);
    }
  });
}
