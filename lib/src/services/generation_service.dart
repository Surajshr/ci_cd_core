import '../core/filesystem/app_file_system.dart';
import '../generators/android/android_signing_generator.dart';
import '../generators/fastlane/fastlane_generator.dart';
import '../generators/generation_result.dart';
import '../generators/generator.dart';
import '../generators/gitlab/gitlab_ci_generator.dart';
import '../generators/ios/ios_signing_generator.dart';
import '../models/project_config.dart';
import '../models/project_info.dart';

/// Orchestrates CI/CD file generation for a Flutter project.
class GenerationService {
  GenerationService({
    AppFileSystem? fileSystem,
    List<Generator>? generators,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _generators = generators ??
            [
              GitlabCiGenerator(fileSystem: fileSystem),
              FastlaneGenerator(fileSystem: fileSystem),
              AndroidSigningGenerator(fileSystem: fileSystem),
              IosSigningGenerator(fileSystem: fileSystem),
            ];

  final AppFileSystem _fs;
  final List<Generator> _generators;

  /// Runs all registered generators.
  Future<GenerationResult> generateAll({
    required ProjectInfo project,
    required MobileDeployConfig config,
    String? directory,
    GenerationOptions options = const GenerationOptions(),
  }) async {
    final root = directory ?? project.rootPath;
    final files = <GeneratedFileResult>[];

    for (final generator in _generators) {
      final result = await generator.generate(
        project: project,
        config: config,
        projectRoot: root,
        options: options,
      );
      files.addAll(result.files);
    }

    return GenerationResult(files: files, dryRun: options.dryRun);
  }

  /// Human-readable summary for CLI output.
  String summarize(GenerationResult result) {
    final buffer = StringBuffer()
      ..writeln(result.dryRun ? 'Generation preview (dry-run)' : 'Generation result')
      ..writeln();

    for (final file in result.files) {
      buffer.writeln('- ${file.path}: ${_actionLabel(file.action)}');
      if (file.backupPath != null) {
        buffer.writeln('  backup: ${file.backupPath}');
      }
      if (file.diff != null && file.diff!.isNotEmpty) {
        buffer.writeln('  diff:');
        for (final line in file.diff!.split('\n')) {
          buffer.writeln('    $line');
        }
      }
    }

    return buffer.toString().trimRight();
  }

  String _actionLabel(GenerationAction action) {
    switch (action) {
      case GenerationAction.created:
        return 'created';
      case GenerationAction.updated:
        return 'updated';
      case GenerationAction.unchanged:
        return 'unchanged';
      case GenerationAction.wouldCreate:
        return 'would create';
      case GenerationAction.wouldUpdate:
        return 'would update';
      case GenerationAction.skippedExisting:
        return 'skipped (exists; use --force to overwrite)';
      case GenerationAction.backedUp:
        return 'backed up';
    }
  }

  AppFileSystem get fileSystem => _fs;
}
