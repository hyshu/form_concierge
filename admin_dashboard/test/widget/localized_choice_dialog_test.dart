import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:form_concierge_client/form_concierge_client.dart';
import 'package:form_concierge_flutter/src/features/surveys/presentation/widgets/localized_choice_dialog.dart';

import '../support/localized_test_app.dart';

void main() {
  for (final editing in [false, true]) {
    final action = editing ? 'Save' : 'Add';
    testWidgets(
      '$action choice keeps all translations reachable above the keyboard',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(720, 560));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        tester.view.viewInsets = const FakeViewPadding(bottom: 160);
        addTearDown(tester.view.resetViewInsets);
        LocalizedText? submitted;
        await tester.pumpWidget(
          localizedTestApp(
            locale: const Locale('en'),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showLocalizedChoiceDialog(
                    context,
                    title: editing ? 'Edit Choice' : 'Add Choice',
                    primaryLocale: 'en',
                    locales: formContentLocaleCodes,
                    initialText: editing
                        ? LocalizedText.filled('Original')
                        : null,
                    onSubmit: (choice) => submitted = choice,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Other languages'));
        await tester.pumpAndSettle();

        final fields = find.byType(EditableText);
        expect(fields, findsNWidgets(formContentLocaleCodes.length));
        for (final field in tester.widgetList<EditableText>(fields)) {
          field.controller.text = 'Choice';
        }
        await tester.pumpAndSettle();
        expect(fields.last.hitTestable(), findsNothing);
        expect(find.text(action).hitTestable(), findsOneWidget);
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -1200),
        );
        await tester.pumpAndSettle();
        expect(fields.last.hitTestable(), findsOneWidget);
        await tester.enterText(fields.last, 'Son');
        await tester.tap(find.text(action));
        await tester.pumpAndSettle();
        expect(submitted?.values['tr'], 'Son');
        expect(submitted?.values['en'], 'Choice');
      },
    );
  }
}
