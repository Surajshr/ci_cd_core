import '../core/filesystem/app_file_system.dart';
import 'generation_result.dart';

/// Writes generated files with dry-run, backup, and simple unified diffs.
class FileWriter {
  const FileWriter(this._fs);

  final AppFileSystem _fs;

  /// Writes [content] to [path] according to [dryRun] / [overwrite] policy.
  GeneratedFileResult write({
    required String path,
    required String content,
    bool dryRun = false,
    bool overwrite = false,
    bool backup = true,
  }) {
    final normalizedContent = _ensureTrailingNewline(content);
    final existing = _fs.isFile(path) ? _fs.readAsString(path) : null;

    if (existing == null) {
      if (dryRun) {
        return GeneratedFileResult(
          path: path,
          action: GenerationAction.wouldCreate,
          diff: _diff(null, normalizedContent),
        );
      }
      _fs.writeAsString(path, normalizedContent);
      return GeneratedFileResult(
        path: path,
        action: GenerationAction.created,
      );
    }

    final existingNormalized = _ensureTrailingNewline(existing);
    if (existingNormalized == normalizedContent) {
      return GeneratedFileResult(
        path: path,
        action: GenerationAction.unchanged,
      );
    }

    if (!overwrite) {
      return GeneratedFileResult(
        path: path,
        action: GenerationAction.skippedExisting,
        diff: _diff(existingNormalized, normalizedContent),
      );
    }

    if (dryRun) {
      return GeneratedFileResult(
        path: path,
        action: GenerationAction.wouldUpdate,
        diff: _diff(existingNormalized, normalizedContent),
      );
    }

    String? backupPath;
    if (backup) {
      final stamp =
          DateTime.now().toUtc().toIso8601String().replaceAll(':', '');
      backupPath = '$path.bak.$stamp';
      _fs.copyFile(path, backupPath);
    }

    _fs.writeAsString(path, normalizedContent);
    return GeneratedFileResult(
      path: path,
      action: GenerationAction.updated,
      diff: _diff(existingNormalized, normalizedContent),
      backupPath: backupPath,
    );
  }

  String _ensureTrailingNewline(String value) {
    if (value.endsWith('\n')) {
      return value;
    }
    return '$value\n';
  }

  /// Very small line-oriented diff for previews (not a full Myers diff).
  String _diff(String? before, String after) {
    final oldLines = (before ?? '').split('\n');
    final newLines = after.split('\n');
    final buffer = StringBuffer();
    final max = oldLines.length > newLines.length ? oldLines.length : newLines.length;
    for (var i = 0; i < max; i++) {
      final left = i < oldLines.length ? oldLines[i] : null;
      final right = i < newLines.length ? newLines[i] : null;
      if (left == right) {
        continue;
      }
      if (left != null) {
        buffer.writeln('- $left');
      }
      if (right != null) {
        buffer.writeln('+ $right');
      }
    }
    return buffer.toString().trimRight();
  }
}
