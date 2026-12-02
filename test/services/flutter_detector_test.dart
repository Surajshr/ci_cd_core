import 'package:mobile_deploy/src/core/filesystem/app_file_system.dart';
import 'package:mobile_deploy/src/services/detection/flutter_detector.dart';
import 'package:test/test.dart';

void main() {
  test('detects Flutter pubspec metadata', () {
    final fs = MemoryFileSystem(files: {
      'app/pubspec.yaml': '''
name: foodapp
environment:
  sdk: ^3.5.0
dependencies:
  flutter:
    sdk: flutter
''',
    });

    final info = FlutterDetector(fs).detect('app');
    expect(info.detected, isTrue);
    expect(info.name, 'foodapp');
    expect(info.sdkConstraint, '^3.5.0');
    expect(info.hasFlutterDependency, isTrue);
  });

  test('returns absent when pubspec is missing', () {
    final fs = MemoryFileSystem(directories: {'app'});
    final info = FlutterDetector(fs).detect('app');
    expect(info.detected, isFalse);
  });
}
