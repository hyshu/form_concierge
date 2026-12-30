import 'package:flutter/material.dart';
import 'package:form_concierge_client/form_concierge_client.dart';
import 'package:hux/hux.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/utils/open_url.dart';
import '../../../../core/utils/public_survey_url.dart';
import '../../../../core/widgets/hux_icon_action_button.dart';
import '../../../../core/widgets/hux_states.dart';
import '../capsules/survey_list_capsule.dart';
import 'survey_action_buttons.dart';
import 'survey_status_chip.dart';

/// Displays a project's surveys with permitted management actions.
class DashboardProjectCard extends StatelessWidget {
  /// Creates DashboardProjectCard with the supplied values.
  const DashboardProjectCard({
    super.key,
    required this.item,
    required this.canWrite,
    required this.manager,
    required this.apiBaseUri,
    required this.onEditProject,
    required this.onCreateSurvey,
    required this.onOpenSurvey,
    required this.onViewResponses,
    required this.onDeleteSurvey,
  });

  /// The project and surveys displayed by this card.
  final ProjectWithSurveys item;

  /// Whether the current administrator can change survey content.
  final bool canWrite;

  /// The dashboard manager used to perform survey operations.
  final SurveyListManager manager;

  /// The API base URI used to construct public survey links.
  final Uri apiBaseUri;

  /// Called when the user opens the project editor.
  final VoidCallback onEditProject;

  /// Called when the user starts creating a survey in this project.
  final VoidCallback onCreateSurvey;

  /// Called when the user opens a survey for editing.
  final void Function(Survey survey) onOpenSurvey;

  /// Called when the user opens the survey's response results.
  final void Function(Survey survey) onViewResponses;

  /// Called when the user requests deletion of a survey.
  final void Function(Survey survey) onDeleteSurvey;

  /// Space between project metadata and the survey list, and between the
  /// survey list and the bottom of the card.
  static const double _sectionGap = 20;

  /// Builds the widget tree for the current input and state.
  @override
  Widget build(context) {
    final project = item.project;
    return HuxCard(
      margin: const EdgeInsets.only(bottom: 16),
      // Bottom padding matches [_sectionGap] so the gap under surveys equals
      // the gap between project info and surveys.
      padding: const EdgeInsets.fromLTRB(16, 16, 16, _sectionGap),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      project.name,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  HuxButton(
                    onPressed: canWrite ? onCreateSurvey : null,
                    variant: HuxButtonVariant.secondary,
                    size: HuxButtonSize.small,
                    icon: LucideIcons.plus,
                    child: Text(context.tr('Create Survey')),
                  ),
                  HuxButton(
                    onPressed: onEditProject,
                    variant: HuxButtonVariant.secondary,
                    size: HuxButtonSize.small,
                    icon: LucideIcons.settings,
                    child: Text(context.tr('Settings')),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              HuxMetadataItem(icon: LucideIcons.link, text: '/${project.slug}'),
              if (project.customDomain != null)
                HuxMetadataItem(
                  icon: LucideIcons.globe,
                  text: project.customDomain!,
                ),
              HuxMetadataItem(
                icon: LucideIcons.languages,
                text:
                    formContentLocaleLabels[project.defaultLocale] ??
                    project.defaultLocale,
              ),
            ],
          ),
          const SizedBox(height: _sectionGap),
          if (item.surveys.isEmpty)
            HuxEmptyState(
              icon: LucideIcons.circleHelp,
              title: context.tr('No surveys yet'),
              message: context.tr('Create your first survey to get started'),
              action: HuxButton(
                onPressed: canWrite ? onCreateSurvey : null,
                icon: LucideIcons.plus,
                child: Text(context.tr('Create Survey')),
              ),
            )
          else
            Column(
              children: [
                for (final (index, survey) in item.surveys.indexed) ...[
                  if (index > 0) const SizedBox(height: 16),
                  _DashboardSurveyRow(
                    project: project,
                    survey: survey,
                    locale: project.defaultLocale,
                    apiBaseUri: apiBaseUri,
                    onTap: () => onOpenSurvey(survey),
                    onViewResponses: () => onViewResponses(survey),
                    onPublish: canWrite && survey.status == SurveyStatus.draft
                        ? () => manager.publishSurvey(survey.id!)
                        : null,
                    onClose: canWrite && survey.status == SurveyStatus.published
                        ? () => manager.closeSurvey(survey.id!)
                        : null,
                    onReopen: canWrite && survey.status == SurveyStatus.closed
                        ? () => manager.reopenSurvey(survey.id!)
                        : null,
                    onAppListedChanged: canWrite
                        ? (enabled) =>
                              manager.updateSurveyAppListed(survey, enabled)
                        : null,
                    onWebEnabledChanged: canWrite
                        ? (enabled) =>
                              manager.updateSurveyWebEnabled(survey, enabled)
                        : null,
                    onDelete: canWrite ? () => onDeleteSurvey(survey) : null,
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _DashboardSurveyRow extends StatelessWidget {
  const _DashboardSurveyRow({
    required this.project,
    required this.survey,
    required this.locale,
    required this.apiBaseUri,
    required this.onTap,
    required this.onViewResponses,
    this.onPublish,
    this.onClose,
    this.onReopen,
    this.onWebEnabledChanged,
    this.onAppListedChanged,
    this.onDelete,
  });

  final Project project;
  final Survey survey;
  final String locale;
  final Uri apiBaseUri;
  final VoidCallback onTap;
  final VoidCallback onViewResponses;
  final VoidCallback? onPublish;
  final VoidCallback? onClose;
  final VoidCallback? onReopen;
  final ValueChanged<bool>? onWebEnabledChanged;
  final ValueChanged<bool>? onAppListedChanged;
  final VoidCallback? onDelete;

  @override
  Widget build(context) {
    final description = survey.descriptionFor(locale).trim();
    final canOpenPublicForm =
        survey.webEnabled && survey.status == SurveyStatus.published;
    final publicUrl = canOpenPublicForm
        ? publicSurveyUrl(
            apiBaseUri: apiBaseUri,
            project: project,
            survey: survey,
          )
        : null;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            survey.titleFor(locale),
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SurveyStatusChip(status: survey.status),
                      ],
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: HuxTokens.textSecondary(context),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: [
                        HuxMetadataItem(
                          icon: LucideIcons.link,
                          text: survey.slug,
                        ),
                        HuxMetadataItem(
                          icon: LucideIcons.clock3,
                          text: survey.updatedAt.toIsoDateString(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SurveyActionButtons(
                onPublish: onPublish,
                onClose: onClose,
                onReopen: onReopen,
                onDelete: onDelete,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              Wrap(
                spacing: 20,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _publicationSwitch(
                    context,
                    label: context.tr('Web public'),
                    value: survey.webEnabled,
                    onChanged: onWebEnabledChanged,
                    link: publicUrl == null
                        ? null
                        : HuxIconActionButton(
                            icon: LucideIcons.externalLink,
                            onPressed: () => openUrl(publicUrl),
                            tooltip: context.tr('Open public form'),
                          ),
                  ),
                  _publicationSwitch(
                    context,
                    label: context.tr('List in app'),
                    value: survey.appListed,
                    onChanged: onAppListedChanged,
                  ),
                ],
              ),
              HuxButton(
                onPressed: onViewResponses,
                variant: HuxButtonVariant.secondary,
                size: HuxButtonSize.small,
                icon: LucideIcons.chartNoAxesColumn,
                child: Text(context.tr('View Responses')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _publicationSwitch(
    BuildContext context, {
    required String label,
    required bool value,
    required ValueChanged<bool>? onChanged,
    Widget? link,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Semantics(
        label: label,
        child: HuxSwitch(value: value, onChanged: onChanged),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: HuxTokens.textSecondary(context),
          ),
        ),
      ),
      if (link != null) ...[const SizedBox(width: 4), link],
    ],
  );
}
