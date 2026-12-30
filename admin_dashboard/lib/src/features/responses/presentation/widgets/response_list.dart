import 'package:flutter/material.dart';
import 'package:form_concierge_client/form_concierge_client.dart';
import 'package:hux/hux.dart';

import '../../../../core/constants/pagination.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/widgets/admin_media_gallery.dart';
import '../../../../core/widgets/hux_icon_action_button.dart';
import '../../../../core/widgets/hux_states.dart';
import '../capsules/answer_translation_capsule.dart';
import 'answer_translation_text.dart';

/// Widget showing a paginated list of individual responses.
class ResponseList extends StatelessWidget {
  /// The API client used to load data and submit changes.
  final Client client;

  /// The survey responses loaded for the current page.
  final List<SurveyResponse> responses;

  /// The total number of records matching the current query.
  final int totalCount;

  /// The current page index used for pagination.
  final int currentPage;

  /// The number of pages needed to display all matching records.
  final int totalPages;

  /// Whether data is currently being loaded.
  final bool isLoading;

  /// Whether response deletion and reply actions are available.
  final bool canManageResponses;

  /// The error message, when the operation could not complete.
  final String? error;

  /// The survey questions in display order.
  final List<Question> questions;

  /// Available choices indexed by question identifier.
  final Map<int, List<Choice>> choicesByQuestion;

  /// Loaded answers indexed by response identifier.
  final Map<int, List<Answer>> answersByResponseId;

  /// Response identifiers whose answer details are currently loading.
  final Set<int> loadingAnswerIds;

  /// Answer loading errors indexed by response identifier.
  final Map<int, String> answerErrorsByResponseId;

  /// Loaded administrator replies indexed by response identifier.
  final Map<int, List<AdminReply>> repliesByResponseId;

  /// Response identifiers whose replies are currently loading.
  final Set<int> loadingReplyIds;

  /// Reply loading errors indexed by response identifier.
  final Map<int, String> replyErrorsByResponseId;

  /// Optional state and callbacks for translating displayed answers.
  final AnswerTranslationBindings? answerTranslations;

  /// Called when the user selects another response page.
  final void Function(int page) onPageChange;

  /// Called when the user requests deletion of this item.
  final void Function(SurveyResponse response) onDelete;

  /// Called with the response and latest reply IDs shown in the current list.
  final void Function(int responseId, int replyId) onDeleteReply;

  /// Called when the user starts composing a reply to a response.
  final void Function(SurveyResponse response) onReply;

  /// Called when a response is expanded and its details should be loaded.
  final void Function(int responseId) onExpandAnswers;

  /// Creates ResponseList with the supplied values.
  const ResponseList({
    super.key,
    required this.client,
    required this.responses,
    required this.totalCount,
    required this.currentPage,
    required this.totalPages,
    required this.isLoading,
    required this.canManageResponses,
    this.error,
    this.questions = const [],
    this.choicesByQuestion = const {},
    this.answersByResponseId = const {},
    this.loadingAnswerIds = const {},
    this.answerErrorsByResponseId = const {},
    this.repliesByResponseId = const {},
    this.loadingReplyIds = const {},
    this.replyErrorsByResponseId = const {},
    this.answerTranslations,
    required this.onPageChange,
    required this.onDelete,
    required this.onReply,
    required this.onDeleteReply,
    required this.onExpandAnswers,
  });

  /// Builds the widget tree for the current input and state.
  @override
  Widget build(context) {
    if (isLoading && responses.isEmpty) {
      return HuxLoadingState(
        message: context.tr('Loading...'),
        padding: const EdgeInsets.only(top: 16, bottom: 16),
      );
    }

    if (error != null && responses.isEmpty) {
      return HuxErrorState(
        message: context.trMessage(error!),
        onRetry: () => onPageChange(0),
      );
    }

    if (responses.isEmpty) {
      return HuxEmptyState(
        icon: LucideIcons.inbox,
        title: context.tr('No responses yet'),
        message: '',
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: responses.length,
            padding: const EdgeInsets.only(top: 16, bottom: 16),
            itemBuilder: (context, index) {
              final response = responses[index];
              final responseId = response.id;
              return _ResponseTile(
                key: ValueKey(responseId ?? 'response-$index'),
                client: client,
                response: response,
                index: currentPage * kDefaultPageSize + index + 1,
                canManageResponses: canManageResponses,
                questions: questions,
                choicesByQuestion: choicesByQuestion,
                answers: responseId == null
                    ? null
                    : answersByResponseId[responseId],
                isLoadingAnswers:
                    responseId != null && loadingAnswerIds.contains(responseId),
                answersError: responseId == null
                    ? null
                    : answerErrorsByResponseId[responseId],
                replies: responseId == null
                    ? null
                    : repliesByResponseId[responseId],
                isLoadingReplies:
                    responseId != null && loadingReplyIds.contains(responseId),
                repliesError: responseId == null
                    ? null
                    : replyErrorsByResponseId[responseId],
                answerTranslations: answerTranslations,
                onDelete: () => onDelete(response),
                onReply: () => onReply(response),
                onDeleteReply:
                    responseId == null || response.latestReplyId == null
                    ? null
                    : () => onDeleteReply(responseId, response.latestReplyId!),
                onExpand: responseId == null
                    ? null
                    : () => onExpandAnswers(responseId),
              );
            },
          ),
        ),
        if (totalPages > 1)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: HuxTokens.surfacePrimary(context),
              border: Border(
                top: BorderSide(color: HuxTokens.borderSecondary(context)),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                HuxIconActionButton(
                  onPressed: currentPage > 0
                      ? () => onPageChange(currentPage - 1)
                      : null,
                  icon: LucideIcons.chevronLeft,
                  tooltip: context.tr('Previous page'),
                ),
                const SizedBox(width: 16),
                Text(
                  context.tr('Page {currentPage} of {totalPages}', {
                    'currentPage': currentPage + 1,
                    'totalPages': totalPages,
                  }),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(width: 16),
                HuxIconActionButton(
                  onPressed: currentPage < totalPages - 1
                      ? () => onPageChange(currentPage + 1)
                      : null,
                  icon: LucideIcons.chevronRight,
                  tooltip: context.tr('Next page'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _ResponseTile extends StatelessWidget {
  final Client client;
  final SurveyResponse response;
  final int index;
  final bool canManageResponses;
  final List<Question> questions;
  final Map<int, List<Choice>> choicesByQuestion;
  final List<Answer>? answers;
  final bool isLoadingAnswers;
  final String? answersError;
  final List<AdminReply>? replies;
  final bool isLoadingReplies;
  final String? repliesError;
  final AnswerTranslationBindings? answerTranslations;
  final VoidCallback onDelete;
  final VoidCallback onReply;
  final VoidCallback? onDeleteReply;
  final VoidCallback? onExpand;

  const _ResponseTile({
    super.key,
    required this.client,
    required this.response,
    required this.index,
    required this.canManageResponses,
    required this.questions,
    required this.choicesByQuestion,
    required this.answers,
    required this.isLoadingAnswers,
    required this.answersError,
    required this.replies,
    required this.isLoadingReplies,
    required this.repliesError,
    required this.answerTranslations,
    required this.onDelete,
    required this.onReply,
    required this.onDeleteReply,
    required this.onExpand,
  });

  @override
  Widget build(context) {
    final theme = Theme.of(context);
    final deviceInfo = response.deviceInfo;
    final deviceSummary = deviceInfo?.summary;
    final deviceDetails = deviceInfo?.detailSummary;
    final userAgent = _displayableUserAgent(deviceInfo?.userAgent);
    final metadataSummary = _metadataSummary(response.metadata);
    final sourceLocale = answerSourceLocale(
      metadataLocale: response.metadata?['locale'],
      deviceLocale: response.deviceInfo?.locale,
    );

    return HuxCard(
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Theme(
              data: theme.copyWith(
                dividerColor: theme.colorScheme.surface.withValues(alpha: 0),
              ),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(top: 4, bottom: 8),
                onExpansionChanged: (expanded) {
                  if (expanded) onExpand?.call();
                },
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: HuxTokens.surfaceSecondary(context),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '#$index',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: HuxTokens.textSecondary(context),
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    Expanded(
                      child: Text(
                        response.submittedAt.toIsoDateTimeString(),
                        style: theme.textTheme.titleSmall,
                      ),
                    ),
                    if (response.replyCount > 0) ...[
                      const SizedBox(width: 8),
                      HuxBadge(
                        label: context.tr('Replied'),
                        variant: HuxBadgeVariant.success,
                        size: HuxBadgeSize.small,
                      ),
                    ],
                  ],
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          response.userId != null
                              ? LucideIcons.user
                              : LucideIcons.userRound,
                          size: 16,
                          color: HuxTokens.iconSecondary(context),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          response.userId != null
                              ? context.tr('User #{id}', {
                                  'id': response.userId,
                                })
                              : context.tr('Anonymous'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: HuxTokens.textSecondary(context),
                          ),
                        ),
                      ],
                    ),
                    if (deviceSummary != null) ...[
                      const SizedBox(height: 4),
                      _InfoRow(
                        icon: LucideIcons.monitorSmartphone,
                        text: deviceSummary,
                        color: HuxTokens.textSecondary(context),
                      ),
                    ],
                    if (deviceDetails != null) ...[
                      const SizedBox(height: 4),
                      _InfoRow(
                        icon: LucideIcons.info,
                        text: deviceDetails,
                        color: HuxTokens.textSecondary(context),
                      ),
                    ],
                    if (userAgent != null) ...[
                      const SizedBox(height: 4),
                      Tooltip(
                        message: userAgent,
                        child: _InfoRow(
                          icon: LucideIcons.globe,
                          text: userAgent,
                          color: HuxTokens.textSecondary(context),
                        ),
                      ),
                    ],
                    if (metadataSummary != null) ...[
                      const SizedBox(height: 4),
                      _InfoRow(
                        icon: LucideIcons.tags,
                        text: metadataSummary,
                        color: HuxTokens.textSecondary(context),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      context.tr('View answers'),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: HuxTokens.textSecondary(context),
                      ),
                    ),
                  ],
                ),
                children: [
                  _AnswersBody(
                    client: client,
                    questions: questions,
                    choicesByQuestion: choicesByQuestion,
                    answers: answers,
                    followUp: response.followUp,
                    isLoading: isLoadingAnswers,
                    error: answersError,
                    replies: replies,
                    isLoadingReplies: isLoadingReplies,
                    repliesError: repliesError,
                    responseId: response.id,
                    sourceLocale: sourceLocale,
                    answerTranslations: answerTranslations,
                  ),
                ],
              ),
            ),
          ),
          if (canManageResponses)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                HuxIconActionButton(
                  onPressed: onReply,
                  icon: LucideIcons.reply,
                  tooltip: context.tr('Reply'),
                ),
                if (onDeleteReply != null)
                  HuxIconActionButton(
                    onPressed: isLoadingReplies ? null : onDeleteReply,
                    icon: LucideIcons.messageSquareX,
                    tooltip: context.tr('Delete reply'),
                    destructive: true,
                  ),
                HuxIconActionButton(
                  onPressed: onDelete,
                  icon: LucideIcons.trash2,
                  tooltip: context.tr('Delete response'),
                  destructive: true,
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// HTTP client library defaults are not useful in the response list.
  /// For example, the Dart HTTP package sends a library-specific user agent.
  String? _displayableUserAgent(String? userAgent) {
    final value = userAgent?.trim();
    if (value == null || value.isEmpty) return null;
    if (_isLibraryUserAgent(value)) return null;
    return value;
  }

  bool _isLibraryUserAgent(String userAgent) {
    return RegExp(
      r'^(Dart|okhttp|Go-http-client|python-requests|curl|Wget|PostmanRuntime|node-fetch|undici)(/|\s|$)',
      caseSensitive: false,
    ).hasMatch(userAgent);
  }

  String? _metadataSummary(Map<String, dynamic>? metadata) {
    if (metadata == null || metadata.isEmpty) return null;
    final values = metadata.entries.take(4).map((entry) {
      final value = entry.value;
      final display = switch (value) {
        null => 'null',
        String() => value,
        num() || bool() => '$value',
        List() => '[${value.length}]',
        Map() => '{${value.length}}',
        _ => '$value',
      };
      return '${entry.key}: $display';
    });
    return values.join(' / ');
  }
}

class _AnswersBody extends StatelessWidget {
  final Client client;
  final List<Question> questions;
  final Map<int, List<Choice>> choicesByQuestion;
  final List<Answer>? answers;
  final FollowUp? followUp;
  final bool isLoading;
  final String? error;
  final List<AdminReply>? replies;
  final bool isLoadingReplies;
  final String? repliesError;
  final int? responseId;
  final String? sourceLocale;
  final AnswerTranslationBindings? answerTranslations;

  const _AnswersBody({
    required this.client,
    required this.questions,
    required this.choicesByQuestion,
    required this.answers,
    this.followUp,
    required this.isLoading,
    required this.error,
    required this.replies,
    required this.isLoadingReplies,
    required this.repliesError,
    required this.responseId,
    required this.sourceLocale,
    required this.answerTranslations,
  });

  @override
  Widget build(context) {
    if (isLoading) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: HuxTokens.primary(context),
              ),
            ),
            const SizedBox(width: 12),
            Text(context.tr('Loading...')),
          ],
        ),
      );
    }

    if (error != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              context.trMessage(error!),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.error,
              ),
            ),
          ),
          _RepliesSection(
            replies: replies,
            isLoading: isLoadingReplies,
            error: repliesError,
          ),
        ],
      );
    }

    if (answers == null) {
      return _RepliesSection(
        replies: replies,
        isLoading: isLoadingReplies,
        error: repliesError,
      );
    }

    final questionById = {
      for (final question in questions)
        if (question.id != null) question.id!: question,
    };
    final sortedAnswers = List<Answer>.from(answers!)
      ..sort((a, b) {
        final aOrder = questionById[a.questionId]?.orderIndex ?? a.questionId;
        final bOrder = questionById[b.questionId]?.orderIndex ?? b.questionId;
        return aOrder.compareTo(bOrder);
      });

    if (sortedAnswers.isEmpty && followUp == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              context.tr('No answers for this response'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: HuxTokens.textSecondary(context),
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
          _RepliesSection(
            replies: replies,
            isLoading: isLoadingReplies,
            error: repliesError,
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sortedAnswers.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              context.tr('No answers for this response'),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: HuxTokens.textSecondary(context),
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        for (final answer in sortedAnswers)
          _AnswerRow(
            key: ValueKey('answer-${answer.id ?? answer.questionId}'),
            client: client,
            question: questionById[answer.questionId],
            answer: answer,
            choices: choicesByQuestion[answer.questionId] ?? const [],
            sourceLocale: sourceLocale,
            answerTranslations: answerTranslations,
          ),
        if (followUp != null) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Text(
              context.tr('Follow-up interview'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Text(
              context.tr('Follow-up status: {status}', {
                'status': followUp!.status.name,
              }),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: HuxTokens.textSecondary(context),
              ),
            ),
          ),
          for (final item in followUp!.items)
            _FollowUpAnswerRow(
              key: ValueKey('follow-up-${item.id}'),
              client: client,
              item: item,
              responseId: responseId,
              sourceLocale: sourceLocale,
              answerTranslations: answerTranslations,
            ),
        ],
        _RepliesSection(
          replies: replies,
          isLoading: isLoadingReplies,
          error: repliesError,
        ),
      ],
    );
  }
}

class _RepliesSection extends StatelessWidget {
  final List<AdminReply>? replies;
  final bool isLoading;
  final String? error;

  const _RepliesSection({
    required this.replies,
    required this.isLoading,
    required this.error,
  });

  @override
  Widget build(context) {
    if (isLoading) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: HuxTokens.primary(context),
              ),
            ),
            const SizedBox(width: 12),
            Text(context.tr('Loading...')),
          ],
        ),
      );
    }

    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Text(
          context.trMessage(error!),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.error,
          ),
        ),
      );
    }

    if (replies == null || replies!.isEmpty) return const SizedBox.shrink();

    final sortedReplies = List<AdminReply>.from(replies!)
      ..sort((a, b) {
        final byDate = a.createdAt.compareTo(b.createdAt);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Text(
            context.tr('Replies'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        for (final reply in sortedReplies)
          _ReplyRow(
            key: ValueKey('reply-${reply.id}'),
            reply: reply,
          ),
      ],
    );
  }
}

class _ReplyRow extends StatelessWidget {
  final AdminReply reply;

  const _ReplyRow({super.key, required this.reply});

  @override
  Widget build(context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: HuxTokens.surfaceSecondary(context),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: HuxTokens.borderSecondary(context)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          reply.createdAt.toIsoDateTimeString(),
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: HuxTokens.textSecondary(context),
          ),
        ),
        const SizedBox(height: 8),
        SelectableText(
          reply.body,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    ),
  );
}

class _FollowUpAnswerRow extends StatelessWidget {
  final Client client;
  final FollowUpItem item;
  final int? responseId;
  final String? sourceLocale;
  final AnswerTranslationBindings? answerTranslations;

  const _FollowUpAnswerRow({
    super.key,
    required this.client,
    required this.item,
    required this.responseId,
    required this.sourceLocale,
    required this.answerTranslations,
  });

  @override
  Widget build(context) {
    final answer = item.answer;
    final isImage =
        item.type == QuestionType.imageUpload &&
        answer != null &&
        answer.fileKeys.isNotEmpty;
    final text = answer?.textValue?.trim();
    final translations = answerTranslations;
    final key = translations == null || responseId == null
        ? null
        : followUpAnswerTranslationKey(
            responseId: responseId!,
            itemId: item.id,
            targetLocale: translations.targetLocale,
          );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HuxTokens.surfaceSecondary(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: HuxTokens.borderSecondary(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            item.text,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: HuxTokens.textSecondary(context),
            ),
          ),
          const SizedBox(height: 8),
          if (isImage)
            AdminMediaGallery(client: client, fileKeys: answer.fileKeys)
          else if (text != null && text.isNotEmpty && key != null)
            AnswerTranslationText(
              originalText: text,
              translation: translations!.state.translations[key],
              isLoading: translations.state.loadingKeys.contains(key),
              error: translations.state.errors[key],
              onTranslate: translations.canTranslate(sourceLocale)
                  ? () => translations.translate(
                      key: key,
                      sourceText: text,
                      sourceLocale: sourceLocale,
                    )
                  : null,
            )
          else
            SelectableText(
              _formatFollowUpAnswer(item),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
        ],
      ),
    );
  }

  String _formatFollowUpAnswer(FollowUpItem item) {
    final answer = item.answer;
    if (answer == null) return '—';
    final text = answer.textValue?.trim();
    if (text != null && text.isNotEmpty) return text;
    if (answer.selectedChoiceIds.isEmpty) return '—';
    final labelsById = {
      for (final choice in item.choices) choice.id: choice.label,
    };
    return answer.selectedChoiceIds
        .map((id) => labelsById[id] ?? id)
        .join(', ');
  }
}

class _AnswerRow extends StatelessWidget {
  final Client client;
  final Question? question;
  final Answer answer;
  final List<Choice> choices;
  final String? sourceLocale;
  final AnswerTranslationBindings? answerTranslations;

  const _AnswerRow({
    super.key,
    required this.client,
    required this.question,
    required this.answer,
    required this.choices,
    required this.sourceLocale,
    required this.answerTranslations,
  });

  @override
  Widget build(context) {
    final questionLabel = question?.text ?? 'Q${answer.questionId}';
    final fileKeys = answer.fileKeys;
    final isImage =
        (question?.type == QuestionType.imageUpload ||
            (fileKeys != null && fileKeys.isNotEmpty)) &&
        fileKeys != null &&
        fileKeys.isNotEmpty;
    final text = answer.textValue?.trim();
    final translations = answerTranslations;
    final key = translations == null
        ? null
        : mainAnswerTranslationKey(
            responseId: answer.surveyResponseId,
            questionId: answer.questionId,
            targetLocale: translations.targetLocale,
          );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: HuxTokens.surfaceSecondary(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: HuxTokens.borderSecondary(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            questionLabel,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: HuxTokens.textSecondary(context),
            ),
          ),
          const SizedBox(height: 8),
          if (isImage)
            AdminMediaGallery(client: client, fileKeys: fileKeys)
          else if (text != null && text.isNotEmpty && key != null)
            AnswerTranslationText(
              originalText: text,
              translation: translations!.state.translations[key],
              isLoading: translations.state.loadingKeys.contains(key),
              error: translations.state.errors[key],
              onTranslate: translations.canTranslate(sourceLocale)
                  ? () => translations.translate(
                      key: key,
                      sourceText: text,
                      sourceLocale: sourceLocale,
                    )
                  : null,
              textStyle: Theme.of(context).textTheme.bodyMedium,
            )
          else
            SelectableText(
              _formatAnswerValue(answer, choices),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
        ],
      ),
    );
  }

  String _formatAnswerValue(Answer answer, List<Choice> choices) {
    final text = answer.textValue?.trim();
    if (text != null && text.isNotEmpty) return text;

    final selected = answer.selectedChoiceIds ?? const <int>[];
    if (selected.isEmpty) return '—';

    final labelsById = {
      for (final choice in choices)
        if (choice.id != null) choice.id!: choice.text,
    };
    return selected.map((id) => labelsById[id] ?? '[#$id]').join(', ');
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _InfoRow({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(context) => Row(
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: color,
          ),
        ),
      ),
    ],
  );
}
