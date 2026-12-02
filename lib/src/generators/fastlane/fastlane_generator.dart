import '../../core/filesystem/app_file_system.dart';
import '../../core/utils/version.dart';
import '../../models/project_config.dart';
import '../../models/project_info.dart';
import '../file_writer.dart';
import '../generation_result.dart';
import '../generator.dart';
import '../template_engine/template_engine.dart';
import '../templates/flutter_templates.dart';

/// Generates Fastlane directory files for Android/iOS deployment.
class FastlaneGenerator implements Generator {
  FastlaneGenerator({
    AppFileSystem? fileSystem,
    TemplateEngine? templateEngine,
  })  : _fs = fileSystem ?? const IoFileSystem(),
        _templates = templateEngine ?? const TemplateEngine();

  final AppFileSystem _fs;
  final TemplateEngine _templates;

  @override
  String get id => 'fastlane';

  @override
  Future<GenerationResult> generate({
    required ProjectInfo project,
    required MobileDeployConfig config,
    required String projectRoot,
    GenerationOptions options = const GenerationOptions(),
  }) async {
    final writer = FileWriter(_fs);
    final dir = _fs.join(projectRoot, 'fastlane');
    final files = <GeneratedFileResult>[];

    final appfilePath = _fs.join(dir, 'Appfile');
    files.add(
      writer.write(
        path: appfilePath,
        content: renderAppfile(project),
        dryRun: options.dryRun,
        overwrite: options.overwrite,
        backup: options.backup,
      ),
    );

    final fastfilePath = _fs.join(dir, 'Fastfile');
    files.add(
      writer.write(
        path: fastfilePath,
        content: renderFastfile(config, project: project),
        dryRun: options.dryRun,
        overwrite: options.overwrite,
        backup: options.backup,
      ),
    );

    files.add(
      writer.write(
        path: _fs.join(projectRoot, 'Gemfile.example'),
        content: _templates.render(FlutterTemplates.gemfileExample, {
          'generator_version': packageVersion,
        }),
        dryRun: options.dryRun,
        overwrite: options.overwrite,
        backup: options.backup,
      ),
    );

    return GenerationResult(files: files, dryRun: options.dryRun);
  }

  String renderAppfile(ProjectInfo project) {
    return _templates.render(FlutterTemplates.fastlaneAppfile, {
      'generator_version': packageVersion,
      'android_package_name':
          project.android.packageId ?? 'com.example.app',
      'ios_bundle_id': project.ios.bundleId ?? 'com.example.app',
    });
  }

  String renderFastfile(
    MobileDeployConfig config, {
    ProjectInfo? project,
  }) {
    final flavor = config.deployment.android.flavor;
    final flavorBlock = (flavor == null || flavor.isEmpty)
        ? '    # No product flavor configured\n'
        : '    UI.message("Using Android flavor: $flavor")\n';

    final defaultPlatform = config.deployment.android.enabled
        ? 'android'
        : (config.deployment.ios.enabled ? 'ios' : 'android');

    final bundleId = project?.ios.bundleId ?? 'com.example.app';

    final groups = config.deployment.ios.testflightGroups
        .map((g) => g.trim())
        .where((g) => g.isNotEmpty)
        .toList(growable: false);
    final groupsRuby = groups.isEmpty
        ? 'nil'
        : '[${groups.map((g) => '"${_escapeRuby(g)}"').join(', ')}]';

    return _templates.render(FlutterTemplates.fastlaneFastfile, {
      'generator_version': packageVersion,
      'default_platform': defaultPlatform,
      'build_number_strategy': config.build.buildNumber,
      'android_lane': config.deployment.android.lane,
      'android_distribution': config.deployment.android.distribution.toYaml(),
      'android_play_track': config.deployment.android.distribution.playTrack,
      'android_flavor_block': flavorBlock.trimRight(),
      'android_aab_path': _aabPath(flavor),
      'ios_lane': config.deployment.ios.lane,
      'ios_scheme': config.deployment.ios.scheme,
      'ios_distribution': config.deployment.ios.distribution.toYaml(),
      'ios_testflight_groups': groupsRuby,
      'ios_bundle_id': bundleId,
      if (project != null)
        'android_package_name':
            project.android.packageId ?? 'com.example.app',
    });
  }

  /// Relative to `fastlane/` directory.
  String _aabPath(String? flavor) {
    if (flavor == null || flavor.trim().isEmpty) {
      return '../build/app/outputs/bundle/release/app-release.aab';
    }
    final name = flavor.trim();
    return '../build/app/outputs/bundle/${name}Release/app-$name-release.aab';
  }

  String _escapeRuby(String value) =>
      value.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
}
