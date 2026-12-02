/// GitLab CI/CD variable metadata.
///
/// The secret [value] is optional and must never be logged.
class GitlabVariable {
  const GitlabVariable({
    required this.key,
    this.value,
    this.variableType = 'env_var',
    this.protected = false,
    this.masked = false,
    this.raw = false,
    this.environmentScope = '*',
    this.description,
  });

  final String key;
  final String? value;
  final String variableType;
  final bool protected;
  final bool masked;
  final bool raw;
  final String environmentScope;
  final String? description;

  factory GitlabVariable.fromJson(Map<String, dynamic> json) {
    return GitlabVariable(
      key: json['key']?.toString() ?? '',
      value: json['value']?.toString(),
      variableType: json['variable_type']?.toString() ?? 'env_var',
      protected: json['protected'] == true,
      masked: json['masked'] == true,
      raw: json['raw'] == true,
      environmentScope: json['environment_scope']?.toString() ?? '*',
      description: json['description']?.toString(),
    );
  }

  /// JSON body for create/update. Omits null [value] on update-only metadata.
  Map<String, dynamic> toRequestBody({bool includeValue = true}) {
    return <String, dynamic>{
      'key': key,
      if (includeValue && value != null) 'value': value,
      'variable_type': variableType,
      'protected': protected,
      'masked': masked,
      'raw': raw,
      'environment_scope': environmentScope,
      if (description != null) 'description': description,
    };
  }

  /// Safe summary that never includes the secret value.
  Map<String, Object?> toSafeJson() => {
        'key': key,
        'variable_type': variableType,
        'protected': protected,
        'masked': masked,
        'raw': raw,
        'environment_scope': environmentScope,
        if (description != null) 'description': description,
      };
}

/// Result of idempotent variable provisioning.
enum VariableProvisionAction {
  created,
  updated,
  unchanged,
  skipped,
}

class VariableProvisionResult {
  const VariableProvisionResult({
    required this.key,
    required this.action,
  });

  final String key;
  final VariableProvisionAction action;
}
