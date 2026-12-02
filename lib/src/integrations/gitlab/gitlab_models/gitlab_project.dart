/// GitLab project summary used by Mobile Deploy.
class GitlabProject {
  const GitlabProject({
    required this.id,
    required this.name,
    required this.pathWithNamespace,
    this.description,
    this.defaultBranch,
    this.webUrl,
    this.httpUrlToRepo,
    this.sshUrlToRepo,
    this.visibility,
  });

  final int id;
  final String name;
  final String pathWithNamespace;
  final String? description;
  final String? defaultBranch;
  final String? webUrl;
  final String? httpUrlToRepo;
  final String? sshUrlToRepo;
  final String? visibility;

  factory GitlabProject.fromJson(Map<String, dynamic> json) {
    return GitlabProject(
      id: _asInt(json['id']),
      name: json['name']?.toString() ?? '',
      pathWithNamespace: json['path_with_namespace']?.toString() ?? '',
      description: json['description']?.toString(),
      defaultBranch: json['default_branch']?.toString(),
      webUrl: json['web_url']?.toString(),
      httpUrlToRepo: json['http_url_to_repo']?.toString(),
      sshUrlToRepo: json['ssh_url_to_repo']?.toString(),
      visibility: json['visibility']?.toString(),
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
