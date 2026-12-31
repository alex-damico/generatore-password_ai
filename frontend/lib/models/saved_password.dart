/// Normalizes optional notes by trimming whitespace and returning `null` when empty.
String? normalizeNotes(String? value) {
  final trimmed = value?.trim();
  if (trimmed == null || trimmed.isEmpty) {
    return null;
  }
  return trimmed;
}

/// Domain model representing a saved service password entry returned by the API.
final class SavedPassword {
  const SavedPassword({
    required this.id,
    required this.serviceName,
    required this.username,
    required this.password,
    required this.createdAt,
    this.notes,
  });

  factory SavedPassword.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final serviceName = json['serviceName'];
    final username = json['username'];
    final password = json['password'];
    final notes = json['notes'];
    final createdAt = json['createdAt'];

    if (id is! int ||
        serviceName is! String ||
        serviceName.trim().isEmpty ||
        username is! String ||
        username.trim().isEmpty ||
        password is! String ||
        password.trim().isEmpty ||
        (notes != null && notes is! String) ||
        createdAt is! String ||
        createdAt.trim().isEmpty) {
      throw const FormatException('Invalid saved password payload.');
    }

    return SavedPassword(
      id: id,
      serviceName: serviceName,
      username: username,
      password: password,
      notes: normalizeNotes(notes as String?),
      createdAt: createdAt,
    );
  }

  final int id;
  final String serviceName;
  final String username;
  final String password;
  final String? notes;
  final String createdAt;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SavedPassword &&
            id == other.id &&
            serviceName == other.serviceName &&
            username == other.username &&
            password == other.password &&
            notes == other.notes &&
            createdAt == other.createdAt;
  }

  @override
  int get hashCode =>
      Object.hash(id, serviceName, username, password, notes, createdAt);

  @override
  String toString() =>
      'SavedPassword(id: $id, serviceName: "$serviceName", username: "$username", notes: ${notes == null ? 'null' : '"$notes"'}, createdAt: "$createdAt")';
}

/// Request payload sent to `POST /saved-passwords` and `PUT /saved-passwords/{id}`.
final class SavePasswordRequest {
  const SavePasswordRequest({
    required this.serviceName,
    required this.username,
    required this.password,
    this.notes,
  });

  final String serviceName;
  final String username;
  final String password;
  final String? notes;

  Map<String, dynamic> toJson() {
    return {
      'serviceName': serviceName,
      'username': username,
      'password': password,
      'notes': normalizeNotes(notes),
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is SavePasswordRequest &&
            serviceName == other.serviceName &&
            username == other.username &&
            password == other.password &&
            notes == other.notes;
  }

  @override
  int get hashCode => Object.hash(serviceName, username, password, notes);

  @override
  String toString() =>
      'SavePasswordRequest(serviceName: "$serviceName", username: "$username", notes: ${notes == null ? 'null' : '"$notes"'})';
}

/// Domain exception surfaced when a saved-password API operation fails.
final class SavedPasswordException implements Exception {
  const SavedPasswordException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'SavedPasswordException($statusCode): $message';
}
