import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/config/app_config.dart';
import '../core/constants/app_strings.dart';
import '../models/saved_password.dart';

/// Contract for managing saved service passwords via the backend API.
abstract interface class SavedPasswordService {
  Future<List<SavedPassword>> fetchAll({String? search});

  Future<SavedPassword> fetchById(int id);

  Future<SavedPassword> save(SavePasswordRequest request);

  Future<SavedPassword> updateSavedPassword({
    required int id,
    required String serviceName,
    required String username,
    required String password,
    String? notes,
  });

  Future<void> delete(int id);

  void dispose();
}

/// HTTP implementation of [SavedPasswordService].
class HttpSavedPasswordService implements SavedPasswordService {
  HttpSavedPasswordService({
    http.Client? client,
    Uri? baseUri,
    Duration timeout = AppConfig.requestTimeout,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _baseUri = baseUri ?? AppConfig.savedPasswordsUri,
       _timeout = timeout;

  final http.Client _client;
  final bool _ownsClient;
  final Uri _baseUri;
  final Duration _timeout;

  Uri _listUri(String? search) {
    final trimmed = search?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return _baseUri;
    }

    final queryParameters = <String, dynamic>{
      ..._baseUri.queryParametersAll,
      'search': trimmed,
    };
    return _baseUri.replace(queryParameters: queryParameters);
  }

  Uri _itemUri(int id) {
    final normalizedPath = _baseUri.path.endsWith('/')
        ? '${_baseUri.path}$id'
        : '${_baseUri.path}/$id';
    return _baseUri.replace(path: normalizedPath);
  }

  @override
  Future<List<SavedPassword>> fetchAll({String? search}) async {
    final response = await _send(() => _client.get(_listUri(search)));

    if (response.statusCode == 200) {
      return _parseListResponse(response.body);
    }

    throw SavedPasswordException(
      _extractErrorMessage(response),
      statusCode: response.statusCode,
    );
  }

  @override
  Future<SavedPassword> fetchById(int id) async {
    final response = await _send(() => _client.get(_itemUri(id)));

    if (response.statusCode == 200) {
      return _parseSingleResponse(response.body);
    }

    throw SavedPasswordException(
      _extractErrorMessage(response),
      statusCode: response.statusCode,
    );
  }

  @override
  Future<SavedPassword> save(SavePasswordRequest request) async {
    final response = await _send(
      () => _client.post(
        _baseUri,
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(request.toJson()),
      ),
    );

    if (response.statusCode == 201 || response.statusCode == 200) {
      return _parseSingleResponse(response.body);
    }

    throw SavedPasswordException(
      _extractErrorMessage(response),
      statusCode: response.statusCode,
    );
  }

  @override
  Future<SavedPassword> updateSavedPassword({
    required int id,
    required String serviceName,
    required String username,
    required String password,
    String? notes,
  }) async {
    final payload = SavePasswordRequest(
      serviceName: serviceName,
      username: username,
      password: password,
      notes: notes,
    );
    final response = await _send(
      () => _client.put(
        _itemUri(id),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode(payload.toJson()),
      ),
    );

    if (response.statusCode == 200) {
      return _parseSingleResponse(response.body);
    }

    throw SavedPasswordException(
      _extractErrorMessage(response),
      statusCode: response.statusCode,
    );
  }

  @override
  Future<void> delete(int id) async {
    final response = await _send(() => _client.delete(_itemUri(id)));

    if (response.statusCode == 204) {
      return;
    }

    throw SavedPasswordException(
      _extractErrorMessage(response),
      statusCode: response.statusCode,
    );
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(_timeout);
    } on TimeoutException {
      throw const SavedPasswordException(AppStrings.timeoutError);
    } on http.ClientException {
      throw const SavedPasswordException(AppStrings.networkError);
    } catch (_) {
      throw const SavedPasswordException(AppStrings.networkError);
    }
  }

  List<SavedPassword> _parseListResponse(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is! List) {
        throw const FormatException('Expected a JSON array response.');
      }

      return decoded.map((entry) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException('Expected a JSON object item.');
        }
        return SavedPassword.fromJson(entry);
      }).toList();
    } on FormatException {
      throw const SavedPasswordException(AppStrings.invalidResponseError);
    }
  }

  SavedPassword _parseSingleResponse(String responseBody) {
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Expected a JSON object response.');
      }
      return SavedPassword.fromJson(decoded);
    } on FormatException {
      throw const SavedPasswordException(AppStrings.invalidResponseError);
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
