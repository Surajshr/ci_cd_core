import '../../core/filesystem/app_file_system.dart';
import '../../core/utils/version.dart';
import '../../models/project_config.dart';
import '../../models/project_info.dart';
import '../file_writer.dart';
import '../generation_result.dart';
import '../generator.dart';
import '../template_engine/template_engine.dart';
import '../templates/flutter_templates.dart';

/// Generates `.gitlab-ci.yml` for Flutter + Fastlane deployments.
class GitlabCiGenerator implements Generator {
  GitlabCiGenerator({
    AppFileSystem? fileSystem,
    TemplateEngine? templateEngine,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _templates = templateEngine ?? const TemplateEngine();

  final AppFileSystem _fs;
  final TemplateEngine _templates;

  @override
  String get id => 'gitlab_ci';

  @override
  Future<GenerationResult> generate({
    required ProjectInfo project,
    required MobileDeployConfig config,
    required String projectRoot,
    GenerationOptions options = const GenerationOptions(),
  }) async {
    final writer = FileWriter(_fs);
    final path = _fs.join(projectRoot, '.gitlab-ci.yml');
    final content = renderContent(config, project: project);

    final result = writer.write(
      path: path,
      content: content,
      dryRun: options.dryRun,
      overwrite: options.overwrite,
      backup: options.backup,
    );

    return GenerationResult(files: [result], dryRun: options.dryRun);
  }

  /// Renders YAML content without writing (useful for tests/previews).
  String renderContent(
    MobileDeployConfig config, {
    ProjectInfo? project,
  }) {
    final flavor = config.deployment.android.flavor;
    final flutterBuildArgs = (flavor == null || flavor.trim().isEmpty)
        ? ''
        : '--flavor ${flavor.trim()}';

    final androidJobs = config.deployment.android.enabled
        ? _templates.render(FlutterTemplates.androidDeployJob, {
            'deploy_branch': config.gitlab.branch,
            'android_lane': config.deployment.android.lane,
            'android_flavor': flavor?.trim().isNotEmpty == true
                ? flavor!.trim()
                : 'default',
            'android_distribution':
                config.deployment.android.distribution.toYaml(),
            'android_package_name':
                project?.android.packageId ?? 'com.example.app',
            'android_flutter_build_args': flutterBuildArgs,
          })
        : '';

    final iosJobs = config.deployment.ios.enabled
        ? _templates.render(FlutterTemplates.iosDeployJob, {
            'deploy_branch': config.gitlab.branch,
            'ios_lane': config.deployment.ios.lane,
            'ios_scheme': config.deployment.ios.scheme,
            'ios_distribution': config.deployment.ios.distribution.toYaml(),
            'ios_bundle_id': project?.ios.bundleId ?? 'com.example.app',
          })
        : '';

    return _templates.render(FlutterTemplates.gitlabCi, {
      'generator_version': packageVersion,
      'build_number_strategy': config.build.buildNumber,
      'android_runner_tag': 'linux',
      'ios_runner_tag': 'macos',
      'android_jobs': androidJobs.trimRight(),
      'ios_jobs': iosJobs.trimRight(),
    });
  }
}
