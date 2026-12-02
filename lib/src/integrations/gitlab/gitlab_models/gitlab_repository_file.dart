/// GitLab repository file payload.
class GitlabRepositoryFile {
  const GitlabRepositoryFile({
    required this.filePath,
    required this.content,
    this.branch,
    this.commitId,
    this.contentSha256,
    this.encoding = 'text',
  });

  final String filePath;
  final String content;
  final String? branch;
  final String? commitId;
  final String? contentSha256;
  final String encoding;

  factory GitlabRepositoryFile.fromJson(Map<String, dynamic> json) {
    final encoding = json['encoding']?.toString() ?? 'text';
    var content = json['content']?.toString() ?? '';
    if (encoding == 'base64') {
      // Leave decoding to callers that need binary; text files are usually text.
      content = content;
    }
    return GitlabRepositoryFile(
      filePath: json['file_path']?.toString() ?? '',
      content: content,
      branch: json['ref']?.toString(),
      commitId: json['commit_id']?.toString(),
      contentSha256: json['content_sha256']?.toString(),
      encoding: encoding,
    );
  }
}
