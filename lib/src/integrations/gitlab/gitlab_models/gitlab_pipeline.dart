/// GitLab pipeline summary.
class GitlabPipeline {
  const GitlabPipeline({
    required this.id,
    required this.iid,
    required this.status,
    required this.ref,
    this.webUrl,
    this.sha,
  });

  final int id;
  final int iid;
  final String status;
  final String ref;
  final String? webUrl;
  final String? sha;

  factory GitlabPipeline.fromJson(Map<String, dynamic> json) {
    return GitlabPipeline(
      id: _asInt(json['id']),
      iid: _asInt(json['iid']),
      status: json['status']?.toString() ?? '',
      ref: json['ref']?.toString() ?? '',
      webUrl: json['web_url']?.toString(),
      sha: json['sha']?.toString(),
    );
  }

  static int _asInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.toInt();
    }
    throw FormatException('Expected int, got $value');
  }
}
