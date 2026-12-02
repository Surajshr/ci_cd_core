import 'package:mobile_deploy/src/core/filesystem/app_file_system.dart';
import 'package:mobile_deploy/src/services/detection/android_detector.dart';
import 'package:test/test.dart';

void main() {
  test('parses applicationId, flavors, and signing config', () {
    final fs = MemoryFileSystem(files: {
      'app/android/app/build.gradle': '''
android {
    namespace "com.example.flavored"
    defaultConfig {
        applicationId "com.example.flavored"
    }
    productFlavors {
        prod {
            dimension "env"
        }
        dev {
            dimension "env"
        }
    }
    signingConfigs {
        release {}
    }
}
''',
    });

    final info = AndroidDetector(fs).detect('app');
    expect(info.detected, isTrue);
    expect(info.applicationId, 'com.example.flavored');
    expect(info.namespace, 'com.example.flavored');
    expect(info.flavors, ['prod', 'dev']);
    expect(info.hasSigningConfig, isTrue);
    expect(info.usesKotlinDsl, isFalse);
  });

  test('prefers Kotlin DSL when present', () {
    final fs = MemoryFileSystem(files: {
      'app/android/app/build.gradle.kts': '''
android {
    namespace = "com.example.cicd"
    defaultConfig {
        applicationId = "com.example.cicd"
    }
}
''',
    });

    final info = AndroidDetector(fs).detect('app');
    expect(info.usesKotlinDsl, isTrue);
    expect(info.applicationId, 'com.example.cicd');
  });

  test('returns absent without android directory', () {
    final fs = MemoryFileSystem(directories: {'app'});
    expect(AndroidDetector(fs).detect('app').detected, isFalse);
  });
}
