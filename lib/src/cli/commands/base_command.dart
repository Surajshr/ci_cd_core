import 'package:args/command_runner.dart';
import 'package:logging/logging.dart';

import '../../core/errors/app_exception.dart';
import '../../core/errors/exit_codes.dart';
import '../../core/logging/app_logger.dart';
import '../../core/security/credential_store.dart';
import '../../core/security/os_secure_credential_store.dart';
import '../../core/terminal/terminal.dart';
import '../../integrations/gitlab/gitlab_auth_service.dart';
import '../../integrations/gitlab/gitlab_client.dart';
import '../../services/configuration_service.dart';
import '../../services/diagnostic_service.dart';
import '../../services/generation_service.dart';
import '../../services/project_detection_service.dart';
import '../../services/project_inspection_service.dart';
import '../../services/validation_service.dart';
import '../../workflows/deploy_workflow.dart';
import '../../workflows/rollback_workflow.dart';
import '../../workflows/setup_workflow.dart';

/// Shared context for CLI commands.
class CliContext {
  factory CliContext({
    required Terminal terminal,
    required AppLogger logger,
    required bool verbose,
    ProjectDetectionService? detectionService,
    ProjectInspectionService? inspectionService,
    ConfigurationService? configurationService,
    GenerationService? generationService,
    ValidationService? validationService,
    DiagnosticService? diagnosticService,
    CredentialStore? credentialStore,
    GitlabAuthService? gitlabAuthService,
    SetupWorkflow? setupWorkflow,
    DeployWorkflow? deployWorkflow,
    RollbackWorkflow? rollbackWorkflow,
    Future<GitlabClient> Function()? gitlabClientProvider,
  }) {
    final store = credentialStore ?? createDefaultCredentialStore();
    final detection = detectionService ?? ProjectDetectionService();
    final inspection =
        inspectionService ?? const ProjectInspectionService();
    final configuration = configurationService ?? ConfigurationService();
    final generation = generationService ?? GenerationService();
    final validation = validationService ?? ValidationService();
    final diagnostic = diagnosticService ?? DiagnosticService();
    final auth =
        gitlabAuthService ?? GitlabAuthService(credentialStore: store);

    return CliContext._(
      terminal: terminal,
      logger: logger,
      verbose: verbose,
      detectionService: detection,
      inspectionService: inspection,
      configurationService: configuration,
      generationService: generation,
      validationService: validation,
      diagnosticService: diagnostic,
      credentialStore: store,
      gitlabAuthService: auth,
      setupWorkflow: setupWorkflow ??
          SetupWorkflow(
            terminal: terminal,
            detectionService: detection,
            configurationService: configuration,
            generationService: generation,
            validationService: validation,
            gitlabAuthService: auth,
            clientProvider: gitlabClientProvider,
          ),
      deployWorkflow: deployWorkflow ??
          DeployWorkflow(
            terminal: terminal,
            detectionService: detection,
            configurationService: configuration,
            validationService: validation,
            gitlabAuthService: auth,
            clientProvider: gitlabClientProvider,
          ),
      rollbackWorkflow: rollbackWorkflow ??
          RollbackWorkflow(
            terminal: terminal,
            detectionService: detection,
            configurationService: configuration,
            gitlabAuthService: auth,
            clientProvider: gitlabClientProvider,
          ),
    );
  }

  CliContext._({
    required this.terminal,
    required this.logger,
    required this.verbose,
    required this.detectionService,
    required this.inspectionService,
    required this.configurationService,
    required this.generationService,
    required this.validationService,
    required this.diagnosticService,
    required this.credentialStore,
    required this.gitlabAuthService,
    required this.setupWorkflow,
    required this.deployWorkflow,
    required this.rollbackWorkflow,
  });

  final Terminal terminal;
  final AppLogger logger;
  final bool verbose;
  final ProjectDetectionService detectionService;
  final ProjectInspectionService inspectionService;
  final ConfigurationService configurationService;
  final GenerationService generationService;
  final ValidationService validationService;
  final DiagnosticService diagnosticService;
  final CredentialStore credentialStore;
  final GitlabAuthService gitlabAuthService;
  final SetupWorkflow setupWorkflow;
  final DeployWorkflow deployWorkflow;
  final RollbackWorkflow rollbackWorkflow;

  Logger commandLogger(String name) => logger.child(name);
}

/// Base command that returns an [int] exit code and uses [CliContext].
abstract class MobileDeployCommand extends Command<int> {
  MobileDeployCommand(this.context);

  final CliContext context;

  Terminal get terminal => context.terminal;

  Logger get log => context.commandLogger(name);

  @override
  void printUsage() => terminal.writeln(usage);

  /// Marks a command as deferred to a later implementation phase.
  Never notImplemented({required String plannedPhase}) {
    throw NotImplementedException(name, plannedPhase: plannedPhase);
  }

  @override
  Future<int> run();
}

/// Helper for commands that succeed with no work.
int success() => ExitCodes.success;
