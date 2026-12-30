import 'package:form_concierge_client/form_concierge_client.dart';
import 'package:rearch/rearch.dart';

import '../../../../core/capsules/client_capsule.dart';
import '../../../../core/capsules/keyed_state.dart';
import '../../../../core/capsules/manager_operation.dart';
import '../../../../core/constants/pagination.dart';

/// State for the response list.
class ResponseListState {
  /// The survey responses loaded for the current page.
  final List<SurveyResponse> responses;

  /// The total number of records matching the current query.
  final int totalCount;

  /// Whether data is currently being loaded.
  final bool isLoading;

  /// Whether a response export is being downloaded.
  final bool isExporting;

  /// The error message, when the operation could not complete.
  final String? error;

  /// The current page index used for pagination.
  final int currentPage;

  /// The maximum number of records requested per page.
  final int pageSize;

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

  /// Creates ResponseListState with the supplied values.
  const ResponseListState({
    this.responses = const [],
    this.totalCount = 0,
    this.isLoading = true,
    this.isExporting = false,
    this.error,
    this.currentPage = 0,
    this.pageSize = kDefaultPageSize,
    this.questions = const [],
    this.choicesByQuestion = const {},
    this.answersByResponseId = const {},
    this.loadingAnswerIds = const {},
    this.answerErrorsByResponseId = const {},
    this.repliesByResponseId = const {},
    this.loadingReplyIds = const {},
    this.replyErrorsByResponseId = const {},
  });

  /// Creates the initial state before any data has been loaded.
  factory ResponseListState.initial() => const ResponseListState();

  /// Returns a copy with the supplied state changes.
  ResponseListState copyWith({
    List<SurveyResponse>? responses,
    int? totalCount,
    bool? isLoading,
    bool? isExporting,
    String? error,
    int? currentPage,
    int? pageSize,
    List<Question>? questions,
    Map<int, List<Choice>>? choicesByQuestion,
    Map<int, List<Answer>>? answersByResponseId,
    Set<int>? loadingAnswerIds,
    Map<int, String>? answerErrorsByResponseId,
    Map<int, List<AdminReply>>? repliesByResponseId,
    Set<int>? loadingReplyIds,
    Map<int, String>? replyErrorsByResponseId,
  }) => ResponseListState(
    responses: responses ?? this.responses,
    totalCount: totalCount ?? this.totalCount,
    isLoading: isLoading ?? this.isLoading,
    isExporting: isExporting ?? this.isExporting,
    error: error,
    currentPage: currentPage ?? this.currentPage,
    pageSize: pageSize ?? this.pageSize,
    questions: questions ?? this.questions,
    choicesByQuestion: choicesByQuestion ?? this.choicesByQuestion,
    answersByResponseId: answersByResponseId ?? this.answersByResponseId,
    loadingAnswerIds: loadingAnswerIds ?? this.loadingAnswerIds,
    answerErrorsByResponseId:
        answerErrorsByResponseId ?? this.answerErrorsByResponseId,
    repliesByResponseId: repliesByResponseId ?? this.repliesByResponseId,
    loadingReplyIds: loadingReplyIds ?? this.loadingReplyIds,
    replyErrorsByResponseId:
        replyErrorsByResponseId ?? this.replyErrorsByResponseId,
  );

  /// The number of pages needed to display all matching records.
  int get totalPages => (totalCount / pageSize).ceil();
}

/// Capsule using keyed state pattern for per-survey response lists.
KeyedStateAccessors<int, ResponseListState> responseListStateCapsule(
  CapsuleHandle use,
) => createKeyedState(use, ResponseListState.initial);

/// Capsule that provides the response list manager.
ResponseListManager responseListManagerCapsule(CapsuleHandle use) {
  final (getState, setState) = use(responseListStateCapsule);
  final client = use(clientCapsule);

  return ResponseListManager(
    getState: getState,
    setState: setState,
    client: client,
  );
}

/// Result of a request to remove one specific latest reply.
enum ReplyDeletionResult { deleted, changed, failed }

/// Manager class for response list operations.
class ResponseListManager {
  /// Reads the current state for the supplied record identifier.
  final ResponseListState Function(int surveyId) getState;
  final void Function(int surveyId, ResponseListState state) _setState;
  final Client _client;

  /// Creates ResponseListManager with the supplied values.
  ResponseListManager({
    required this.getState,
    required this._setState,
    required this._client,
  });

  /// Monotonic token per survey so stale page loads cannot overwrite newer ones.
  final Map<int, int> _loadGenerations = {};

  /// Load responses for a survey with pagination.
  Future<void> loadResponses(int surveyId, {int page = 0}) async {
    final generation = (_loadGenerations[surveyId] ?? 0) + 1;
    _loadGenerations[surveyId] = generation;
    final state = getState(surveyId);
    _setState(
      surveyId,
      state.copyWith(isLoading: true, currentPage: page, error: null),
    );

    try {
      final responses = await _client.responseAnalytics.getResponses(
        surveyId,
        limit: state.pageSize,
        offset: page * state.pageSize,
      );
      final count = await _client.responseAnalytics.getResponseCount(surveyId);
      // Question labels are needed when expanding individual answer content.
      final questions = state.questions.isEmpty
          ? await _client.questionAdmin.getForSurvey(surveyId)
          : state.questions;
      final choicesByQuestion = state.choicesByQuestion.isEmpty
          ? await _client.questionAdmin.getChoicesByQuestion(questions)
          : state.choicesByQuestion;

      if (_loadGenerations[surveyId] != generation) return;
      _setState(
        surveyId,
        getState(surveyId).copyWith(
          responses: responses,
          totalCount: count,
          isLoading: false,
          currentPage: page,
          questions: questions,
          choicesByQuestion: choicesByQuestion,
        ),
      );
    } on Exception catch (e) {
      if (_loadGenerations[surveyId] != generation) return;
      _setState(
        surveyId,
        getState(surveyId).copyWith(
          isLoading: false,
          error: 'Failed to load responses: $e',
        ),
      );
    }
  }

  /// Lazy-load answers for one response when its ExpansionTile is opened.
  Future<void> loadAnswersForResponse(int surveyId, int responseId) async {
    final state = getState(surveyId);
    if (state.answersByResponseId.containsKey(responseId) ||
        state.loadingAnswerIds.contains(responseId)) {
      return;
    }

    final loading = {...state.loadingAnswerIds, responseId};
    final errors = Map<int, String>.from(state.answerErrorsByResponseId)
      ..remove(responseId);
    _setState(
      surveyId,
      state.copyWith(
        loadingAnswerIds: loading,
        answerErrorsByResponseId: errors,
      ),
    );

    try {
      final answers = await _client.responseAnalytics.getAnswersForResponse(
        responseId,
      );
      final current = getState(surveyId);
      final nextAnswers = Map<int, List<Answer>>.from(
        current.answersByResponseId,
      )..[responseId] = answers;
      final nextLoading = {...current.loadingAnswerIds}..remove(responseId);
      _setState(
        surveyId,
        current.copyWith(
          answersByResponseId: nextAnswers,
          loadingAnswerIds: nextLoading,
        ),
      );
    } on Exception catch (e) {
      final current = getState(surveyId);
      final nextLoading = {...current.loadingAnswerIds}..remove(responseId);
      final nextErrors = Map<int, String>.from(
        current.answerErrorsByResponseId,
      )..[responseId] = 'Failed to load answers: $e';
      _setState(
        surveyId,
        current.copyWith(
          loadingAnswerIds: nextLoading,
          answerErrorsByResponseId: nextErrors,
        ),
      );
    }
  }

  /// Lazy-load admin replies for one response when its tile is opened.
  Future<void> loadRepliesForResponse(int surveyId, int responseId) async {
    final state = getState(surveyId);
    final cachedReplies = state.repliesByResponseId[responseId];
    final response = state.responses
        .where((r) => r.id == responseId)
        .firstOrNull;
    final latestId = response?.latestReplyId;
    final cacheIsCurrent =
        cachedReplies != null &&
        (response == null || cachedReplies.length == response.replyCount) &&
        (latestId == null ||
            cachedReplies.any((reply) => reply.id == latestId));
    if (cacheIsCurrent || state.loadingReplyIds.contains(responseId)) {
      return;
    }

    final loading = {...state.loadingReplyIds, responseId};
    final errors = Map<int, String>.from(state.replyErrorsByResponseId)
      ..remove(responseId);
    _setState(
      surveyId,
      state.copyWith(
        loadingReplyIds: loading,
        replyErrorsByResponseId: errors,
      ),
    );

    try {
      final replies = await _client.responseAnalytics.getReplies(responseId);
      final current = getState(surveyId);
      final nextReplies = Map<int, List<AdminReply>>.from(
        current.repliesByResponseId,
      )..[responseId] = replies;
      final nextLoading = {...current.loadingReplyIds}..remove(responseId);
      _setState(
        surveyId,
        current.copyWith(
          repliesByResponseId: nextReplies,
          loadingReplyIds: nextLoading,
        ),
      );
    } on Exception catch (e) {
      final current = getState(surveyId);
      final nextLoading = {...current.loadingReplyIds}..remove(responseId);
      final nextErrors = Map<int, String>.from(current.replyErrorsByResponseId)
        ..[responseId] = 'Failed to load replies: $e';
      _setState(
        surveyId,
        current.copyWith(
          loadingReplyIds: nextLoading,
          replyErrorsByResponseId: nextErrors,
        ),
      );
    }
  }

  /// Loads answer and reply details for the selected survey response.
  Future<void> loadResponseDetails(int surveyId, int responseId) async {
    await Future.wait([
      loadAnswersForResponse(surveyId, responseId),
      loadRepliesForResponse(surveyId, responseId),
    ]);
  }

  /// Delete a response.
  Future<bool> deleteResponse(int surveyId, int responseId) async {
    return _runAndReloadCurrentPage(
      surveyId,
      () => _client.responseAnalytics.deleteResponse(responseId),
      'Failed to delete response',
    );
  }

  /// Refresh the current page and any open reply history, including on conflicts.
  Future<ReplyDeletionResult> deleteLatestReply(
    int surveyId,
    int responseId,
    int replyId,
  ) async {
    var result = ReplyDeletionResult.deleted;
    try {
      await _client.responseAnalytics.deleteLatestReply(responseId, replyId);
    } on ApiException catch (error) {
      if (error.statusCode != 409) return ReplyDeletionResult.failed;
      result = ReplyDeletionResult.changed;
    } on Exception {
      return ReplyDeletionResult.failed;
    }

    final state = getState(surveyId);
    final hadHistory = state.repliesByResponseId.containsKey(responseId);
    if (hadHistory) {
      _setState(
        surveyId,
        state.copyWith(
          repliesByResponseId: {...state.repliesByResponseId}
            ..remove(responseId),
        ),
      );
    }
    await Future.wait([
      loadResponses(surveyId, page: state.currentPage),
      if (hadHistory) loadRepliesForResponse(surveyId, responseId),
    ]);
    return result;
  }

  /// Send an admin reply to the anonymous account behind a response.
  Future<bool> sendReply(
    int surveyId,
    int responseId,
    String body,
  ) async {
    final page = getState(surveyId).currentPage;
    final reply = await runAndReload(
      action: () => _client.responseAnalytics.createReply(responseId, body),
      reload: () => loadResponses(surveyId, page: page),
      setError: (error) => _setError(surveyId, error),
      errorMessage: 'Failed to send reply',
    );
    if (reply == null) return false;

    final current = getState(surveyId);
    final cached = current.repliesByResponseId[responseId];
    if (cached != null && !cached.any((item) => item.id == reply.id)) {
      final nextReplies = Map<int, List<AdminReply>>.from(
        current.repliesByResponseId,
      )..[responseId] = [...cached, reply];
      _setState(
        surveyId,
        current.copyWith(repliesByResponseId: nextReplies),
      );
    }
    return true;
  }

  /// Downloads a response export, or returns null and records an error on failure.
  Future<ResponseExportFile?> exportResponses(
    int surveyId,
    ResponseExportFormat format,
  ) async {
    _setState(
      surveyId,
      getState(surveyId).copyWith(isExporting: true, error: null),
    );
    try {
      final file = await _client.responseAnalytics.exportResponses(
        surveyId,
        format: format,
      );
      _setState(
        surveyId,
        getState(surveyId).copyWith(isExporting: false),
      );
      return file;
    } on Exception catch (e) {
      _setState(
        surveyId,
        getState(surveyId).copyWith(
          isExporting: false,
          error: 'Failed to export responses: $e',
        ),
      );
      return null;
    }
  }

  Future<bool> _runAndReloadCurrentPage(
    int surveyId,
    Future<void> Function() action,
    String errorMessage,
  ) async {
    final page = getState(surveyId).currentPage;
    return runVoidAndReload(
      action: action,
      reload: () => loadResponses(surveyId, page: page),
      setError: (error) => _setError(surveyId, error),
      errorMessage: errorMessage,
    );
  }

  /// Clear error for a survey.
  void clearError(int surveyId) =>
      _setState(surveyId, getState(surveyId).copyWith(error: null));

  void _setError(int surveyId, String error) =>
      _setState(surveyId, getState(surveyId).copyWith(error: error));
}
