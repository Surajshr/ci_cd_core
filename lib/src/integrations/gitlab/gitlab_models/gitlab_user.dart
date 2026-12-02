/// Authenticated GitLab user.
class GitlabUser {
  const GitlabUser({
    required this.id,
    required this.username,
    required this.name,
    this.email,
    this.webUrl,
  });

  final int id;
  final String username;
  final String name;
  final String? email;
  final String? webUrl;

  factory GitlabUser.fromJson(Map<String, dynamic> json) {
    return GitlabUser(
      id: _asInt(json['id']),
      username: json['username']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString(),
      webUrl: json['web_url']?.toString(),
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
