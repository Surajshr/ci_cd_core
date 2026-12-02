/// How a generated file was handled.
enum GenerationAction {
  created,
  updated,
  unchanged,
  wouldCreate,
  wouldUpdate,
  skippedExisting,
  backedUp,
}

/// One file touched (or previewed) by a generator.
class GeneratedFileResult {
  const GeneratedFileResult({
    required this.path,
    required this.action,
    this.diff,
    this.backupPath,
  });

  final String path;
  final GenerationAction action;
  final String? diff;
  final String? backupPath;
}

/// Aggregate outcome of a generation run.
class GenerationResult {
  const GenerationResult({
    required this.files,
    required this.dryRun,
  });

  final List<GeneratedFileResult> files;
  final bool dryRun;

  bool get hasChanges => files.any(
        (file) =>
            file.action == GenerationAction.created ||
            file.action == GenerationAction.updated ||
            file.action == GenerationAction.wouldCreate ||
            file.action == GenerationAction.wouldUpdate,
      );
}
