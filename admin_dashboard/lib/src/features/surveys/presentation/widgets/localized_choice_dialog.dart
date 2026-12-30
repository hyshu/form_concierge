import 'package:flutter/material.dart';
import 'package:form_concierge_client/form_concierge_client.dart';
import 'package:hux/hux.dart';

import '../../../../core/localization/app_localizations.dart';
import 'localized_text_field_group.dart';
import 'localized_text_helpers.dart';
import 'survey_form.dart';

/// Opens a dialog for entering or updating localized choice text.
Future<void> showLocalizedChoiceDialog(
  BuildContext context, {
  required String title,
  required String primaryLocale,
  required Iterable<String> locales,
  required void Function(LocalizedText textTranslations) onSubmit,
  LocalizedText? initialText,
  bool aiTranslateEnabled = false,
  SurveyLocalizedTranslate? onTranslate,
}) => showDialog<void>(
  context: context,
  builder: (context) => _LocalizedChoiceDialog(
    title: title,
    primaryLocale: primaryLocale,
    locales: locales,
    onSubmit: onSubmit,
    initialText: initialText,
    aiTranslateEnabled: aiTranslateEnabled,
    onTranslate: onTranslate,
  ),
);

class _LocalizedChoiceDialog extends StatefulWidget {
  const _LocalizedChoiceDialog({
    required this.title,
    required this.primaryLocale,
    required this.locales,
    required this.onSubmit,
    required this.initialText,
    required this.aiTranslateEnabled,
    required this.onTranslate,
  });

  final String title;
  final String primaryLocale;
  final Iterable<String> locales;
  final ValueChanged<LocalizedText> onSubmit;
  final LocalizedText? initialText;
  final bool aiTranslateEnabled;
  final SurveyLocalizedTranslate? onTranslate;

  @override
  State<_LocalizedChoiceDialog> createState() => _LocalizedChoiceDialogState();
}

class _LocalizedChoiceDialogState extends State<_LocalizedChoiceDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _controllers = createLocalizedTextControllers(widget.initialText);

  @override
  void dispose() {
    disposeLocalizedTextControllers(_controllers);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onTranslate = widget.onTranslate;
    final editing = widget.initialText != null;
    return AlertDialog(
      scrollable: true,
      constraints: const BoxConstraints(maxWidth: 500),
      backgroundColor: HuxTokens.surfaceElevated(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: HuxTokens.borderPrimary(context)),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              widget.title,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: HuxTokens.textPrimary(context),
              ),
            ),
          ),
          CloseButton(onPressed: () => Navigator.pop(context)),
        ],
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: LocalizedTextFieldGroup(
            controllers: _controllers,
            primaryLocale: widget.primaryLocale,
            locales: widget.locales,
            labelText: context.tr('Choice text'),
            requiredMessage: context.tr('Choice text is required'),
            autofocus: !editing,
            aiTranslateEnabled: widget.aiTranslateEnabled,
            onTranslate: onTranslate == null
                ? null
                : ({
                    required sourceLocale,
                    required sourceText,
                    required targetLocales,
                  }) => onTranslate(
                    sourceLocale: sourceLocale,
                    sourceText: sourceText,
                    targetLocales: targetLocales,
                    fieldKind: 'choice',
                  ),
          ),
        ),
      ),
      actions: [
        HuxButton(
          onPressed: () => Navigator.pop(context),
          variant: HuxButtonVariant.secondary,
          child: Text(context.tr('Cancel')),
        ),
        HuxButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              widget.onSubmit(
                localizedTextFromControllers(
                  _controllers,
                  locales: widget.locales,
                ),
              );
              Navigator.pop(context);
            }
          },
          icon: editing ? LucideIcons.save : LucideIcons.plus,
          child: Text(context.tr(editing ? 'Save' : 'Add')),
        ),
      ],
    );
  }
}
