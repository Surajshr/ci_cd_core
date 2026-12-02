import '../core/filesystem/app_file_system.dart';
import '../core/process/process_runner.dart';
import '../integrations/gitlab/gitlab_auth_service.dart';
import '../models/project_config.dart';
import '../models/project_info.dart';
import 'validation_result.dart';

/// Shared inputs for validators (read-only).
class ValidationContext {
  const ValidationContext({
    required this.projectRoot,
    required this.fileSystem,
    required this.processRunner,
    this.project,
    this.config,
    this.gitlabAuthService,
    this.checkRemoteGitlab = false,
  });

  final String projectRoot;
  final AppFileSystem fileSystem;
  final ProcessRunner processRunner;
  final ProjectInfo? project;
  final MobileDeployConfig? config;
  final GitlabAuthService? gitlabAuthService;
  final bool checkRemoteGitlab;
}

/// Composable validation unit.
abstract class Validator {
  String get name;

  Future<List<ValidationCheck>> validate(ValidationContext context);
}
