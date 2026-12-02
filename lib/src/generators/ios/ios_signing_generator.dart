import '../../core/filesystem/app_file_system.dart';
import '../../core/utils/version.dart';
import '../../models/project_config.dart';
import '../../models/project_info.dart';
import '../file_writer.dart';
import '../generation_result.dart';
import '../generator.dart';
import '../template_engine/template_engine.dart';
import '../templates/ios_signing_templates.dart';

/// Generates iOS Match / ASC helper files (examples only — never secrets).
class IosSigningGenerator implements Generator {
  IosSigningGenerator({
    AppFileSystem? fileSystem,
    TemplateEngine? templateEngine,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _templates = templateEngine ?? const TemplateEngine();

  final AppFileSystem _fs;
  final TemplateEngine _templates;

  @override
  String get id => 'ios_signing';

  @override
  Future<GenerationResult> generate({
    required ProjectInfo project,
    required MobileDeployConfig config,
    required String projectRoot,
    GenerationOptions options = const GenerationOptions(),
  }) async {
    if (!config.deployment.ios.enabled || !project.ios.detected) {
      return GenerationResult(files: const [], dryRun: options.dryRun);
    }

    final writer = FileWriter(_fs);
    final fastlaneDir = _fs.join(projectRoot, 'fastlane');
    final vars = <String, String>{
      'generator_version': packageVersion,
      'ios_bundle_id': project.ios.bundleId ?? 'com.example.app',
    };

    final files = <GeneratedFileResult>[
      writer.write(
        path: _fs.join(fastlaneDir, 'Matchfile.example'),
        content: _templates.render(IosSigningTemplates.matchfileExample, vars),
        dryRun: options.dryRun,
        overwrite: options.overwrite,
        backup: options.backup,
      ),
      writer.write(
        path: _fs.join(fastlaneDir, 'ios_signing_env.example'),
        content: _templates.render(IosSigningTemplates.matchEnvExample, vars),
        dryRun: options.dryRun,
        overwrite: options.overwrite,
        backup: options.backup,
      ),
    ];

    return GenerationResult(files: files, dryRun: options.dryRun);
  }
}
