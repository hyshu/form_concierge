import 'package:form_concierge_client/form_concierge_client.dart';
import 'package:rearch/rearch.dart';

import '../../../../core/capsules/client_capsule.dart';
import '../../../../core/capsules/manager_operation.dart';

/// State for the survey list.
class SurveyListState {
  /// The loaded projects together with their surveys.
  final List<ProjectWithSurveys> projects;

  /// Whether data is currently being loaded.
  final bool isLoading;

  /// The error message, when the operation could not complete.
  final String? error;

  /// Creates SurveyListState with the supplied values.
  const SurveyListState({
    this.projects = const [],
    this.isLoading = true,
    this.error,
  });

  /// Creates the initial state before any data has been loaded.
  factory SurveyListState.initial() => const SurveyListState();

  /// The surveys included in the project result.
  List<Survey> get surveys =>
      projects.expand((project) => project.surveys).toList();

  /// Returns a copy with the supplied state changes.
  SurveyListState copyWith({
    List<ProjectWithSurveys>? projects,
    bool? isLoading,
    String? error,
  }) => SurveyListState(
    projects: projects ?? this.projects,
    isLoading: isLoading ?? this.isLoading,
    error: error,
  );
}

/// Capsule that manages the survey list.
SurveyListManager surveyListCapsule(CapsuleHandle use) {
  final (state, setState) = use.state(SurveyListState.initial());
  final client = use(clientCapsule);

  return SurveyListManager(
    state: state,
    setState: setState,
    client: client,
  );
}

/// Manager class for survey list operations.
class SurveyListManager {
  /// The current state snapshot exposed by this manager.
  final SurveyListState state;
  final void Function(SurveyListState) _setState;
  final Client _client;

  /// Creates SurveyListManager with the supplied values.
  SurveyListManager({
    required this.state,
    required this._setState,
    required this._client,
  });

  /// Load all projects and surveys for the current user.
  Future<void> loadProjects() async {
    _setState(state.copyWith(isLoading: true, error: null));
    try {
      final projects = await _client.projectAdmin.list();
      _setState(state.copyWith(projects: projects, isLoading: false));
    } on Exception catch (e) {
      _setState(
        state.copyWith(
          isLoading: false,
          error: 'Failed to load projects: $e',
        ),
      );
    }
  }

  /// Reloads projects and their surveys for the dashboard.
  Future<void> loadSurveys() => loadProjects();

  /// Loads a project by identifier, returning null if it is unavailable or the request
  /// fails.
  Future<ProjectWithSurveys?> getProject(int projectId) async {
    try {
      return await _client.projectAdmin.getById(projectId);
    } on Exception catch (e) {
      _setState(
        state.copyWith(
          error: 'Failed to load project: $e',
        ),
      );
      return null;
    }
  }

  /// Creates a project and reloads the dashboard, returning null on failure.
  Future<Project?> createProject(Project project) => runAndReload(
    action: () => _client.projectAdmin.create(project),
    reload: loadProjects,
    setError: _setError,
    errorMessage: 'Failed to create project',
  );

  /// Updates a project and reloads the dashboard, returning null on failure.
  Future<Project?> updateProject(Project project) => runAndReload(
    action: () => _client.projectAdmin.update(project),
    reload: loadProjects,
    setError: _setError,
    errorMessage: 'Failed to update project',
  );

  /// Deletes a project and reloads the dashboard, returning whether the operation
  /// succeeded.
  Future<bool> deleteProject(int projectId) => runVoidAndReload(
    action: () => _client.projectAdmin.delete(projectId),
    reload: loadSurveys,
    setError: _setError,
    errorMessage: 'Failed to delete project',
  );

  /// Delete a survey by ID.
  Future<bool> deleteSurvey(int surveyId) => runVoidAndReload(
    action: () => _client.surveyAdmin.delete(surveyId),
    reload: loadSurveys,
    setError: _setError,
    errorMessage: 'Failed to delete survey',
  );

  /// Publish a survey.
  Future<bool> publishSurvey(int surveyId) => runVoidAndReload(
    action: () => _client.surveyAdmin.publish(surveyId),
    reload: loadSurveys,
    setError: _setError,
    errorMessage: 'Failed to publish survey',
  );

  /// Close a survey.
  Future<bool> closeSurvey(int surveyId) => runVoidAndReload(
    action: () => _client.surveyAdmin.close(surveyId),
    reload: loadSurveys,
    setError: _setError,
    errorMessage: 'Failed to close survey',
  );

  /// Reopen a closed survey.
  Future<bool> reopenSurvey(int surveyId) => runVoidAndReload(
    action: () => _client.surveyAdmin.reopen(surveyId),
    reload: loadSurveys,
    setError: _setError,
    errorMessage: 'Failed to reopen survey',
  );

  /// Changes public web availability and reloads the dashboard on success.
  Future<bool> updateSurveyWebEnabled(Survey survey, bool enabled) =>
      runVoidAndReload(
        action: () => _client.surveyAdmin.updatePublication(
          survey.id!,
          webEnabled: enabled,
        ),
        reload: loadSurveys,
        setError: _setError,
        errorMessage: 'Failed to update web publication',
      );

  /// Changes app listing without changing the public web page.
  Future<bool> updateSurveyAppListed(Survey survey, bool listed) =>
      runVoidAndReload(
        action: () => _client.surveyAdmin.updatePublication(
          survey.id!,
          appListed: listed,
        ),
        reload: loadSurveys,
        setError: _setError,
        errorMessage: 'Failed to update app listing',
      );

  void _setError(String error) => _setState(state.copyWith(error: error));

  /// Clear any error message.
  void clearError() => _setState(state.copyWith(error: null));
}
