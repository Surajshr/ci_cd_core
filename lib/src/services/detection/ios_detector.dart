import 'package:path/path.dart' as p;

import '../../core/filesystem/app_file_system.dart';
import '../../models/project_info.dart';

/// Detects iOS Xcode project metadata under `ios/`.
class IosDetector {
  const IosDetector(this._fs);

  final AppFileSystem _fs;

  static final RegExp _bundleIdPattern = RegExp(
    r'PRODUCT_BUNDLE_IDENTIFIER\s*=\s*([^;\s]+)\s*;',
  );

  IosProjectInfo detect(String projectRoot) {
    final iosDir = _fs.join(projectRoot, 'ios');
    if (!_fs.isDirectory(iosDir)) {
      return IosProjectInfo.absent;
    }

    final xcodeprojPath = _findSuffix(iosDir, '.xcodeproj');
    final xcworkspacePath = _findSuffix(iosDir, '.xcworkspace');
    final schemes = _detectSchemes(xcodeprojPath);
    final bundleId = _detectBundleId(xcodeprojPath);

    return IosProjectInfo(
      detected: true,
      bundleId: bundleId,
      schemes: schemes,
      xcodeprojPath: xcodeprojPath,
      xcworkspacePath: xcworkspacePath,
    );
  }

  String? _findSuffix(String iosDir, String suffix) {
    final names = _fs.listNames(iosDir);
    for (final name in names) {
      if (name.endsWith(suffix)) {
        return _fs.join(iosDir, name);
      }
    }
    return null;
  }

  List<String> _detectSchemes(String? xcodeprojPath) {
    if (xcodeprojPath == null) {
      return const [];
    }
    final schemesDir = _fs.join(
      xcodeprojPath,
      'xcshareddata',
      'xcschemes',
    );
    final names = _fs.listNames(schemesDir);
    return names
        .where((name) => name.endsWith('.xcscheme'))
        .map(p.basenameWithoutExtension)
        .toList()
      ..sort();
  }

  String? _detectBundleId(String? xcodeprojPath) {
    if (xcodeprojPath == null) {
      return null;
    }
    final pbxproj = _fs.join(xcodeprojPath, 'project.pbxproj');
    final contents = _fs.readAsString(pbxproj);
    if (contents == null) {
      return null;
    }

    final matches = _bundleIdPattern.allMatches(contents);
    for (final match in matches) {
      final value = match.group(1)?.trim();
      if (value == null || value.isEmpty) {
        continue;
      }
      // Skip Xcode variable references when a literal also exists.
      if (value.contains('\$(')) {
        continue;
      }
      return value;
    }

    // Fall back to first variable-style identifier if that is all we have.
    final first = _bundleIdPattern.firstMatch(contents)?.group(1)?.trim();
    return first;
  }
}
