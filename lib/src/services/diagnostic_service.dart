import '../core/filesystem/app_file_system.dart';
import '../core/process/process_runner.dart';
import '../integrations/gitlab/gitlab_auth_service.dart';
import '../models/project_config.dart';
import '../models/project_info.dart';
import '../validators/cicd_validators.dart';
import '../validators/gitlab_validators.dart';
import '../validators/project_validators.dart';
import '../validators/tooling_validators.dart';
import '../validators/validation_report_formatter.dart';
import '../validators/validation_result.dart';
import '../validators/validator.dart';

/// Read-only diagnostics for `mobile-deploy doctor`.
///
/// Inspects local tooling and project readiness without modifying files.
class DiagnosticService {
  DiagnosticService({
    AppFileSystem? fileSystem,
    ProcessRunner? processRunner,
    List<Validator>? validators,
    ValidationReportFormatter? formatter,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _process = processRunner ?? const IoProcessRunner(),
        _validators = validators ?? defaultValidators(),
        _formatter = formatter ?? const ValidationReportFormatter();

  final AppFileSystem _fs;
  final ProcessRunner _process;
  final List<Validator> _validators;
  final ValidationReportFormatter _formatter;

  static List<Validator> defaultValidators() => [
        FlutterSdkValidator(),
        DartSdkValidator(),
        GitInstallationValidator(),
        FastlaneInstallationValidator(),
        FlutterProjectValidator(),
        AndroidConfigValidator(),
        IosConfigValidator(),
        GitRepositoryValidator(),
        GitlabAuthValidator(),
        DeploymentConfigValidator(),
        GitlabCiValidator(),
        FastlaneConfigValidator(),
        RunnerRequirementsValidator(),
        RequiredVariablesValidator(),
        DeployReadinessValidator(),
      ];

  Future<ValidationReport> diagnose({
    required String projectRoot,
    ProjectInfo? project,
    MobileDeployConfig? config,
    GitlabAuthService? gitlabAuthService,
    bool checkRemoteGitlab = false,
  }) async {
    final context = ValidationContext(
      projectRoot: projectRoot,
      fileSystem: _fs,
      processRunner: _process,
      project: project,
      config: config,
      gitlabAuthService: gitlabAuthService,
      checkRemoteGitlab: checkRemoteGitlab,
    );

    final checks = <ValidationCheck>[];
    for (final validator in _validators) {
      checks.addAll(await validator.validate(context));
    }
    return ValidationReport(checks);
  }

  String format(ValidationReport report) => _formatter.format(
        report,
        title: 'Doctor',
      );
}
