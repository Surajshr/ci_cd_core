import 'validation_result.dart';
import 'validator.dart';

/// Checks Flutter SDK availability on PATH.
class FlutterSdkValidator implements Validator {
  @override
  String get name => 'Flutter SDK';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final result = await context.processRunner.run('flutter', ['--version']);
    if (result.exitCode == 0) {
      final firstLine = result.stdout.toString().trim().split('\n').first;
      return [
        ValidationCheck.passed(
          validatorName: name,
          description: 'Flutter SDK available${firstLine.isEmpty ? '' : ' ($firstLine)'}',
        ),
      ];
    }
    return [
      ValidationCheck.failed(
        validatorName: name,
        description: 'Flutter SDK not available on PATH.',
        recommendation: 'Install Flutter and ensure `flutter` is on PATH.',
      ),
    ];
  }
}

/// Checks Dart SDK availability on PATH.
class DartSdkValidator implements Validator {
  @override
  String get name => 'Dart SDK';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final result = await context.processRunner.run('dart', ['--version']);
    if (result.exitCode == 0) {
      final version = result.stdout.toString().trim().isNotEmpty
          ? result.stdout.toString().trim()
          : result.stderr.toString().trim();
      return [
        ValidationCheck.passed(
          validatorName: name,
          description: 'Dart SDK available${version.isEmpty ? '' : ' ($version)'}',
        ),
      ];
    }
    return [
      ValidationCheck.failed(
        validatorName: name,
        description: 'Dart SDK not available on PATH.',
        recommendation: 'Install Dart/Flutter and ensure `dart` is on PATH.',
      ),
    ];
  }
}

/// Checks Git CLI availability.
class GitInstallationValidator implements Validator {
  @override
  String get name => 'Git installation';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final result = await context.processRunner.run('git', ['--version']);
    if (result.exitCode == 0) {
      return [
        ValidationCheck.passed(
          validatorName: name,
          description: 'Git available (${result.stdout.toString().trim()})',
        ),
      ];
    }
    return [
      ValidationCheck.failed(
        validatorName: name,
        description: 'Git is not available on PATH.',
        recommendation: 'Install Git to enable repository detection and CI workflows.',
      ),
    ];
  }
}

/// Best-effort Fastlane installation probe (optional locally).
class FastlaneInstallationValidator implements Validator {
  @override
  String get name => 'Fastlane installation';

  @override
  Future<List<ValidationCheck>> validate(ValidationContext context) async {
    final result = await context.processRunner.run('fastlane', ['--version']);
    if (result.exitCode == 0) {
      return [
        ValidationCheck.passed(
          validatorName: name,
          description: 'Fastlane available locally.',
        ),
      ];
    }
    return [
      ValidationCheck.warning(
        validatorName: name,
        description: 'Fastlane is not available locally.',
        recommendation:
            'Install Fastlane locally for debugging, or rely on CI runners that provide it.',
      ),
    ];
  }
}
