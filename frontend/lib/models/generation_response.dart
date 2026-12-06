/// Typed response returned by `POST /genera-password`.
final class GenerationResponse {
  const GenerationResponse({required this.password});

  factory GenerationResponse.fromJson(Map<String, dynamic> json) {
    final password = json['password'];
    if (password is! String || password.isEmpty) {
      throw const FormatException('Missing or empty "password" field.');
    }
    return GenerationResponse(password: password);
  }

  final String password;
}

/// Domain exception surfaced when password or passphrase generation fails.
final class PasswordGenerationException implements Exception {
  const PasswordGenerationException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => 'PasswordGenerationException($statusCode): $message';
}
