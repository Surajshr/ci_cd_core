import 'package:mobile_deploy/src/core/filesystem/app_file_system.dart';
import 'package:mobile_deploy/src/services/detection/ios_detector.dart';
import 'package:test/test.dart';

void main() {
  test('detects bundle id, schemes, and workspace', () {
    final fs = MemoryFileSystem(files: {
      'app/ios/Runner.xcodeproj/project.pbxproj': '''
PRODUCT_BUNDLE_IDENTIFIER = com.example.foodapp;
PRODUCT_BUNDLE_IDENTIFIER = \$(PRODUCT_BUNDLE_IDENTIFIER);
''',
      'app/ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme': '<Scheme/>',
      'app/ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner-Dev.xcscheme':
          '<Scheme/>',
      'app/ios/Runner.xcworkspace/contents.xcworkspacedata': '<Workspace/>',
    });

    final info = IosDetector(fs).detect('app');
    expect(info.detected, isTrue);
    expect(info.bundleId, 'com.example.foodapp');
    expect(info.schemes, ['Runner', 'Runner-Dev']);
    expect(info.xcodeprojPath, endsWith('Runner.xcodeproj'));
    expect(info.xcworkspacePath, endsWith('Runner.xcworkspace'));
  });

  test('returns absent without ios directory', () {
    final fs = MemoryFileSystem(directories: {'app'});
    expect(IosDetector(fs).detect('app').detected, isFalse);
  });
}
