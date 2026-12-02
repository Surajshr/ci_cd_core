import '../core/errors/app_exception.dart';
import '../integrations/gitlab/gitlab_exceptions.dart';
import 'validation_result.dart';
import 'validator.dart';

/// Validates local GitLab authentication state.
class GitlabAuthValidator implements Validator {
  @override
  String get name => 'GitLab authentication';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final auth = context.gitlabAuthService;
    if (auth == null) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'GitLab auth service was not provided.',
        ),
      ];
    }

    final loggedIn = await auth.isLoggedIn();
    if (!loggedIn) {
      return [
        ValidationCheck.failed(
          validatorName: name,
          description: 'Not authenticated with GitLab.',
          recommendation: 'Run: mobile-deploy auth login',
        ),
      ];
    }

    if (!context.checkRemoteGitlab) {
      return [
        ValidationCheck.passed(
          validatorName: name,
          description: 'GitLab credentials are stored locally.',
        ),
      ];
    }

    try {
      final session = await auth.validateStoredSession();
      return [
        ValidationCheck.passed(
          validatorName: name,
          description:
              'GitLab project connected as ${session.user.username} (${session.baseUrl}).',
        ),
      ];
    } on AuthException catch (error) {
      return [
        ValidationCheck.failed(
          validatorName: name,
          description: error.message,
          recommendation: error.details ?? 'Run: mobile-deploy auth login',
        ),
      ];
    } on GitlabException catch (error) {
      return [
        ValidationCheck.failed(
          validatorName: name,
          description: error.message,
          recommendation: 'Re-authenticate with a valid GitLab token.',
        ),
      ];
    }
  }
}

/// Validates GitLab project_id presence in configuration.
class GitlabProjectValidator implements Validator {
  @override
  String get name => 'GitLab project access';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final config = context.config;
    if (config == null) {
      return [
        ValidationCheck.skipped(
          validatorName: name,
          description: 'No mobile_deploy.yaml to inspect for project_id.',
        ),
      ];
    }
    if (config.gitlab.projectId == null) {
      return [
        ValidationCheck.warning(
          validatorName: name,
          description: 'GitLab project_id is not set.',
          recommendation:
              'Run mobile-deploy setup to select a GitLab project, or set gitlab.project_id manually.',
        ),
      ];
    }
    return [
      ValidationCheck.passed(
        validatorName: name,
        description: 'GitLab project_id is set (${config.gitlab.projectId}).',
      ),
    ];
  }
}
