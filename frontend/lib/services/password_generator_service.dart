import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/constants/app_strings.dart';
import '../models/generation_request.dart';
import '../models/generation_response.dart';

/// Contract for communicating with the password generation backend.
abstract interface class PasswordGeneratorService {
  Future<String> generate(GenerationRequest request);

  void dispose();
}

/// HTTP implementation of [PasswordGeneratorService].
class HttpPasswordGeneratorService implements PasswordGeneratorService {
  HttpPasswordGeneratorService({
    http.Client? client,
    Uri? endpoint,
    Duration timeout = AppConfig.requestTimeout,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _endpoint = endpoint ?? AppConfig.generatePasswordUri,
       _timeout = timeout;

  final http.Client _client;
  final bool _ownsClient;
  final Uri _endpoint;
  final Duration _timeout;

  @override
  Future<String> generate(GenerationRequest request) async {
    final http.Response response;
    try {
      response = await _client
          .post(
            _endpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(request.toJson()),
          )
          .timeout(_timeout);
    } on TimeoutException {
      throw const PasswordGenerationException(AppStrings.timeoutError);
    } on http.ClientException {
      throw const PasswordGenerationException(AppStrings.networkError);
    } catch (_) {
      throw const PasswordGenerationException(AppStrings.networkError);
    }

    if (response.statusCode == 200) {
      return _parseSuccessResponse(response.body);
    }

    throw PasswordGenerationException(
      _extractErrorMessage(response),
      statusCode: response.statusCode,
    );
  }

  String _parseSuccessResponse(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected a JSON object response.');
      }
      return GenerationResponse.fromJson(decoded).password;
    } on FormatException {
      throw const PasswordGenerationException(AppStrings.invalidResponseError);
    }
  }

  String _extractErrorMessage(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) {
        final error = decoded['error'];
        if (error is String && error.trim().isNotEmpty) {
          return error.trim();
        }
      }
    } on FormatException {
      // Fallback to HTTP status message when response body is not JSON.
    }
    return AppStrings.serverError(response.statusCode);
  }

  @override
  void dispose() {
    if (_ownsClient) {
      _client.close();
    }
  }
}
