import '../../core/filesystem/app_file_system.dart';
import '../../core/utils/version.dart';
import '../../models/project_config.dart';
import '../../models/project_info.dart';
import '../file_writer.dart';
import '../generation_result.dart';
import '../generator.dart';
import '../template_engine/template_engine.dart';
import '../templates/android_signing_templates.dart';

/// Generates Android signing helper files (examples only — never secrets).
class AndroidSigningGenerator implements Generator {
  AndroidSigningGenerator({
    AppFileSystem? fileSystem,
    TemplateEngine? templateEngine,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _templates = templateEngine ?? const TemplateEngine();

  final AppFileSystem _fs;
  final TemplateEngine _templates;

  @override
  String get id => 'android_signing';

  @override
  Future<GenerationResult> generate({
    required ProjectInfo project,
    required MobileDeployConfig config,
    required String projectRoot,
    GenerationOptions options = const GenerationOptions(),
  }) async {
    if (!config.deployment.android.enabled || !project.android.detected) {
      return GenerationResult(files: const [], dryRun: options.dryRun);
    }

    final writer = FileWriter(_fs);
    final androidDir = _fs.join(projectRoot, 'android');
    final files = <GeneratedFileResult>[];

    final vars = <String, String>{
      'generator_version': packageVersion,
      'package_name': project.android.packageId ?? 'com.example.app',
    };

    files.add(
      writer.write(
        path: _fs.join(androidDir, 'key.properties.example'),
        content: _templates.render(
          AndroidSigningTemplates.keyPropertiesExample,
          vars,
        ),
        dryRun: options.dryRun,
        overwrite: options.overwrite,
        backup: options.backup,
      ),
    );

    final usesKts = project.android.usesKotlinDsl ||
        (project.android.gradlePath?.endsWith('.kts') ?? false);
    final snippetName = usesKts
        ? 'signing_config.gradle.kts.example'
        : 'signing_config.gradle.example';
    final snippetTemplate = usesKts
        ? AndroidSigningTemplates.signingConfigKtsExample
        : AndroidSigningTemplates.signingConfigGroovyExample;

    files.add(
      writer.write(
        path: _fs.join(androidDir, 'app', snippetName),
        content: _templates.render(snippetTemplate, vars),
        dryRun: options.dryRun,
        overwrite: options.overwrite,
        backup: options.backup,
      ),
    );

    return GenerationResult(files: files, dryRun: options.dryRun);
  }
}
