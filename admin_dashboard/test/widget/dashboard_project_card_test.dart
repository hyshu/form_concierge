import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:form_concierge_client/form_concierge_client.dart';
import 'package:form_concierge_flutter/src/features/dashboard/presentation/capsules/survey_list_capsule.dart';
import 'package:form_concierge_flutter/src/features/dashboard/presentation/widgets/dashboard_project_card.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hux/hux.dart';

import '../support/localized_test_app.dart';

void main() {
  final now = DateTime.utc(2026);
  final survey = Survey(
    id: 4,
    projectId: 1,
    slug: 'feedback',
    titleTranslations: LocalizedText.filled('Feedback'),
    descriptionTranslations: LocalizedText.filled(''),
    status: SurveyStatus.published,
    webEnabled: false,
    appListed: true,
    createdAt: now,
    updatedAt: now,
  );

  Future<void> showCard(
    WidgetTester tester,
    Client client, {
    required bool canWrite,
  }) async {
    await tester.pumpWidget(
      localizedTestApp(
        locale: const Locale('ja'),
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 480,
              child: DashboardProjectCard(
                item: ProjectWithSurveys(
                  project: Project(
                    id: 1,
                    slug: 'demo',
                    name: 'Demo',
                    createdAt: now,
                    updatedAt: now,
                  ),
                  surveys: [survey],
                ),
                canWrite: canWrite,
                manager: SurveyListManager(
                  state: const SurveyListState(),
                  setState: (_) {},
                  client: client,
                ),
                apiBaseUri: Uri.parse('https://example.com'),
                onEditProject: () {},
                onCreateSurvey: () {},
                onOpenSurvey: (_) {},
                onViewResponses: (_) {},
                onDeleteSurvey: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('the two switches only update their own publication flag', (
    tester,
  ) async {
    final requests = <Object?>[];
    final client = Client(
      'https://example.com',
      httpClient: MockClient((request) async {
        if (request.method == 'GET') return http.Response('[]', 200);
        expect(request.method, 'PUT');
        expect(request.url.path, '/api/admin/surveys/4/publication');
        requests.add(jsonDecode(request.body));
        return http.Response(jsonEncode(survey.toJson()), 200);
      }),
    );
    addTearDown(client.close);
    client.auth.token = 'admin';
    await showCard(tester, client, canWrite: true);

    expect(find.text('Web公開'), findsOneWidget);
    expect(find.text('アプリ掲載'), findsOneWidget);
    expect(find.byIcon(LucideIcons.externalLink), findsNothing);
    final switches = find.byType(HuxSwitch);
    expect(tester.widget<HuxSwitch>(switches.first).value, isFalse);
    expect(tester.widget<HuxSwitch>(switches.last).value, isTrue);
    await tester.tap(switches.last);
    await tester.pumpAndSettle();
    await tester.tap(switches.first);
    await tester.pumpAndSettle();
    expect(requests, [
      {'appListed': false},
      {'webEnabled': true},
    ]);
  });

  testWidgets('read-only admins cannot change either switch', (tester) async {
    final client = Client('https://example.com');
    addTearDown(client.close);
    await showCard(tester, client, canWrite: false);
    final switches = tester.widgetList<HuxSwitch>(find.byType(HuxSwitch));
    expect(switches, hasLength(2));
    expect(switches.map((s) => s.onChanged), everyElement(isNull));
  });
}
