import 'dart:io';

import 'package:args/args.dart';
import 'package:args/command_runner.dart';
import 'package:logging/logging.dart';

import '../core/errors/app_exception.dart';
import '../core/errors/exit_codes.dart';
import '../core/logging/app_logger.dart';
import '../core/logging/secret_redactor.dart';
import '../core/security/credential_store.dart';
import '../core/terminal/terminal.dart';
import '../core/utils/version.dart';
import '../integrations/gitlab/gitlab_auth_service.dart';
import '../integrations/gitlab/gitlab_client.dart';
import '../services/configuration_service.dart';
import '../services/diagnostic_service.dart';
import '../services/generation_service.dart';
import '../services/project_detection_service.dart';
import '../services/project_inspection_service.dart';
import '../services/validation_service.dart';
import '../workflows/deploy_workflow.dart';
import '../workflows/rollback_workflow.dart';
import '../workflows/setup_workflow.dart';
import 'commands/auth/auth_command.dart';
import 'commands/base_command.dart';
import 'commands/deploy_command.dart';
import 'commands/doctor_command.dart';
import 'commands/init_command.dart';
import 'commands/rollback_command.dart';
import 'commands/runner/runner_command.dart';
import 'commands/setup_command.dart';
import 'commands/status_command.dart';
import 'commands/validate_command.dart';

/// Top-level command runner for the `mobile-deploy` CLI.
class MobileDeployCommandRunner extends CommandRunner<int> {
  MobileDeployCommandRunner({
    Terminal? terminal,
    AppLogger? logger,
    SecretRedactor? redactor,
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
  }) : this._(
          terminal ?? Terminal(),
          logger,
          redactor ?? SecretRedactor(),
          detectionService,
          inspectionService,
          configurationService,
          generationService,
          validationService,
          diagnosticService,
          credentialStore,
          gitlabAuthService,
          setupWorkflow,
          deployWorkflow,
          rollbackWorkflow,
          gitlabClientProvider,
        );

  MobileDeployCommandRunner._(
    this._terminal,
    AppLogger? logger,
    SecretRedactor redactor,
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
  )   : _logger = logger ?? AppLogger(terminal: _terminal, redactor: redactor),
        super(
          packageName,
          'Simplify Flutter mobile CI/CD with GitLab and Fastlane.',
        ) {
    argParser
      ..addFlag(
        'version',
        abbr: 'v',
        negatable: false,
        help: 'Print the $packageName version.',
      )
      ..addFlag(
        'verbose',
        negatable: false,
        help: 'Enable verbose (debug) logging.',
      )
      ..addFlag(
        'no-color',
        negatable: false,
        help: 'Disable ANSI colors in output.',
      );

    final context = CliContext(
      terminal: _terminal,
      logger: _logger,
      verbose: false,
      detectionService: detectionService,
      inspectionService: inspectionService,
      configurationService: configurationService,
      generationService: generationService,
      validationService: validationService,
      diagnosticService: diagnosticService,
      credentialStore: credentialStore,
      gitlabAuthService: gitlabAuthService,
      setupWorkflow: setupWorkflow,
      deployWorkflow: deployWorkflow,
      rollbackWorkflow: rollbackWorkflow,
      gitlabClientProvider: gitlabClientProvider,
    );

    addCommand(InitCommand(context));
    addCommand(SetupCommand(context));
    addCommand(ValidateCommand(context));
    addCommand(StatusCommand(context));
    addCommand(DoctorCommand(context));
    addCommand(DeployCommand(context));
    addCommand(RollbackCommand(context));
    addCommand(RunnerCommand(context));
    addCommand(AuthCommand(context));
  }

  final Terminal _terminal;
  final AppLogger _logger;

  @override
  void printUsage() => _terminal.writeln(usage);

  /// Executes the CLI with [args] and returns a process exit code.
  Future<int> runCommandLine(List<String> args) async {
    try {
      final argResults = parse(args);
      _applyGlobalFlags(argResults);

      if (argResults['version'] == true) {
        _terminal.writeln(packageIdentity);
        return ExitCodes.success;
      }

      final result = await runCommand(argResults);
      return result ?? ExitCodes.success;
    } on UsageException catch (error) {
      _terminal.error(error.message);
      if (error.usage.isNotEmpty) {
        _terminal.writeln();
        _terminal.writeln(error.usage);
      }
      return ExitCodes.usage;
    } on AppException catch (error, stackTrace) {
      return _handleAppException(error, stackTrace);
    } catch (error, stackTrace) {
      return _handleUnexpected(error, stackTrace);
    }
  }

  void _applyGlobalFlags(ArgResults results) {
    if (results['verbose'] == true) {
      _logger.enableVerbose();
      _logger.root.fine('Verbose logging enabled');
    }
  }

  int _handleAppException(AppException error, StackTrace stackTrace) {
    final redacted = _logger.redactor.redact(error.toString());
    _terminal.error(redacted);
    if (_logger.level <= Level.FINE) {
      _terminal.muted(_logger.redactor.redact(stackTrace.toString()));
    }
    return error.exitCode;
  }

  int _handleUnexpected(Object error, StackTrace stackTrace) {
    final redacted = _logger.redactor.redact(error.toString());
    _terminal.error('Unexpected error: $redacted');
    if (_logger.level <= Level.FINE) {
      _terminal.muted(_logger.redactor.redact(stackTrace.toString()));
    } else {
      _terminal.muted('Re-run with --verbose for diagnostic details.');
    }
    return ExitCodes.general;
  }
}

/// Programmatic entry used by `bin/mobile_deploy.dart` and tests.
Future<int> runMobileDeploy(
  List<String> args, {
  Terminal? terminal,
  AppLogger? logger,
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
  final color = !args.contains('--no-color') &&
      !Platform.environment.containsKey('NO_COLOR');
  final effectiveTerminal = terminal ?? Terminal(color: color);
  final runner = MobileDeployCommandRunner(
    terminal: effectiveTerminal,
    logger: logger ?? AppLogger(terminal: effectiveTerminal),
    detectionService: detectionService,
    inspectionService: inspectionService,
    configurationService: configurationService,
    generationService: generationService,
    validationService: validationService,
    diagnosticService: diagnosticService,
    credentialStore: credentialStore,
    gitlabAuthService: gitlabAuthService,
    setupWorkflow: setupWorkflow,
    deployWorkflow: deployWorkflow,
    rollbackWorkflow: rollbackWorkflow,
    gitlabClientProvider: gitlabClientProvider,
  );
  return runner.runCommandLine(args);
}
