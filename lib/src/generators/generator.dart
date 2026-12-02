import '../models/project_config.dart';
import '../models/project_info.dart';
import 'generation_result.dart';

/// Options shared by all file generators.
class GenerationOptions {
  const GenerationOptions({
    this.dryRun = false,
    this.overwrite = false,
    this.backup = true,
  });

  final bool dryRun;
  final bool overwrite;
  final bool backup;
}

/// Contract for template-backed generators.
abstract class Generator {
  String get id;

  Future<GenerationResult> generate({
    required ProjectInfo project,
    required MobileDeployConfig config,
    required String projectRoot,
    GenerationOptions options = const GenerationOptions(),
  });
}
