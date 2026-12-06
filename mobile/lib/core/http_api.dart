import 'dart:async';
import 'dart:convert';
import 'dart:io' show InternetAddress, IOException, SocketException;
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

import '../models/models.dart';
import 'token_store.dart';
import 'visionmate_api.dart';

class HttpVisionMateApi implements VisionMateApi {
  String baseUrl;
  final http.Client _client;
  final TokenStore tokens;
  String? _access;

  HttpVisionMateApi({
    required this.baseUrl,
    required this.tokens,
    http.Client? client,
  }) : _client = client ?? http.Client();

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> _headers({bool json = true, String? access}) => {
        if (json) 'Content-Type': 'application/json',
        if ((access ?? _access) != null) 'Authorization': 'Bearer ${access ?? _access}',
      };

  Future<String?> _currentAccess() async => _access ??= await tokens.access;

  @override
  Future<bool> hasSession() async {
    final access = await _currentAccess();
    if (access == null) return false;
    try {
      await me();
      return true;
    } on ApiException catch (error) {
      if (error.code == 'not_authenticated') return false;
      rethrow;
    }
  }

  @override
  Future<ServerHealth> health() async {
    final response = await _send(() => _client.get(_uri('/api/health/'), headers: _headers(json: false)));
    return ServerHealth.fromJson(_decode(response));
  }

  @override
  Future<AuthResult> login(String email, String password) async {
    final response = await _send(
      () => _client.post(
        _uri('/api/auth/token/'),
        headers: _headers(),
        body: jsonEncode({'email': email, 'password': password}),
      ),
    );
    final data = _decode(response);
    final result = AuthResult.fromJson(data);
    await _store(result);
    return result;
  }

  @override
  Future<AuthResult> register({
    required String email,
    required String password,
    String fullName = '',
    String phone = '',
  }) async {
    final response = await _send(
      () => _client.post(
        _uri('/api/auth/register/'),
        headers: _headers(),
        body: jsonEncode({
          'email': email,
          'password': password,
          'password_confirm': password,
          'full_name': fullName,
          'phone': phone,
        }),
      ),
    );
    final result = AuthResult.fromJson(_decode(response));
    await _store(result);
    return result;
  }

  Future<void> _store(AuthResult result) async {
    _access = result.access;
    await tokens.save(result.access, result.refresh);
  }

  @override
  Future<User> me() async {
    final response = await _authorized(
      (headers) => _client.get(_uri('/api/auth/me/'), headers: headers),
    );
    return User.fromJson(_decode(response));
  }

  @override
  Future<UserSettings> settings() async {
    final response = await _authorized(
      (headers) => _client.get(_uri('/api/auth/settings/'), headers: headers),
    );
    return UserSettings.fromJson(_decode(response));
  }

  @override
  Future<UserSettings> updateSettings(Map<String, dynamic> patch) async {
    final response = await _authorized(
      (headers) => _client.patch(
        _uri('/api/auth/settings/'),
        headers: headers,
        body: jsonEncode(patch),
      ),
    );
    return UserSettings.fromJson(_decode(response));
  }

  @override
  Future<EmergencyContact> emergencyContact() async {
    final response = await _authorized(
      (headers) => _client.get(_uri('/api/auth/emergency-contact/'), headers: headers),
    );
    return EmergencyContact.fromJson(_decode(response));
  }

  @override
  Future<EmergencyContact> updateEmergencyContact(Map<String, dynamic> patch) async {
    final response = await _authorized(
      (headers) => _client.patch(
        _uri('/api/auth/emergency-contact/'),
        headers: headers,
        body: jsonEncode(patch),
      ),
    );
    return EmergencyContact.fromJson(_decode(response));
  }

  @override
  Future<Analysis> analyze(
    Uint8List bytes, {
    required String filename,
    String? question,
    String? language,
  }) async {
    Future<http.StreamedResponse> send(Map<String, String> headers) async {
      final request = http.MultipartRequest('POST', _uri('/api/vision/analyze/'));
      request.headers.addAll(headers);
      // The backend validates the part's Content-Type (415 otherwise), so it must
      // be set explicitly; MultipartFile defaults to application/octet-stream.
      request.files.add(http.MultipartFile.fromBytes('image', bytes,
          filename: filename, contentType: _imageType(bytes, filename)));
      if (question != null && question.trim().isNotEmpty) {
        request.fields['question'] = question.trim();
      }
      if (language != null) request.fields['language'] = language;
      return _client.send(request);
    }

    final access = await _currentAccess();
    var response = await _sendStreamed(() => send(_headers(access: access)));
    if (response.statusCode == 401) {
      final refreshed = await _refresh();
      if (refreshed) {
        response = await _sendStreamed(() => send(_headers()));
      }
    }
    final body = await response.stream.bytesToString();
    final data = _handleBody(response.statusCode, body);
    return Analysis.fromJson(data);
  }

  @override
  Future<HandwritingResult> handwriting(
    Uint8List bytes, {
    required String filename,
    String? language,
  }) async {
    Future<http.StreamedResponse> send(Map<String, String> headers) async {
      final request = http.MultipartRequest('POST', _uri('/api/vision/handwriting/'));
      request.headers.addAll(headers);
      request.files.add(http.MultipartFile.fromBytes('image', bytes,
          filename: filename, contentType: _imageType(bytes, filename)));
      if (language != null) request.fields['language'] = language;
      return _client.send(request);
    }

    final access = await _currentAccess();
    var response = await _sendStreamed(() => send(_headers(access: access)));
    if (response.statusCode == 401) {
      if (await _refresh()) {
        response = await _sendStreamed(() => send(_headers()));
      }
    }
    final body = await response.stream.bytesToString();
    final data = _handleBody(response.statusCode, body);
    return HandwritingResult.fromJson(data);
  }

  @override
  Future<LetterResult> recognizeLetter(
    Uint8List bytes, {
    required String filename,
    String? language,
  }) async {
    Future<http.StreamedResponse> send(Map<String, String> headers) async {
      final request = http.MultipartRequest('POST', _uri('/api/vision/letter/'));
      request.headers.addAll(headers);
      request.files.add(http.MultipartFile.fromBytes('image', bytes,
          filename: filename, contentType: _imageType(bytes, filename)));
      if (language != null) request.fields['language'] = language;
      return _client.send(request);
    }

    final access = await _currentAccess();
    var response = await _sendStreamed(() => send(_headers(access: access)));
    if (response.statusCode == 401) {
      final refreshed = await _refresh();
      if (refreshed) {
        response = await _sendStreamed(() => send(_headers()));
      }
    }
    final body = await response.stream.bytesToString();
    final data = _handleBody(response.statusCode, body);
    return LetterResult.fromJson(data);
  }

  @override
  Future<List<AnalysisSummary>> history() async {
    final response = await _authorized(
      (headers) => _client.get(_uri('/api/vision/history/'), headers: headers),
    );
    final data = _decode(response);
    final results = (data['results'] as List<dynamic>? ?? const []);
    return results
        .map((item) => AnalysisSummary.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<Analysis> historyDetail(int id) async {
    final response = await _authorized(
      (headers) => _client.get(_uri('/api/vision/history/$id/'), headers: headers),
    );
    return Analysis.fromJson(_decode(response));
  }

  @override
  Future<void> logout() async {
    final refresh = await tokens.refresh;
    if (refresh != null) {
      try {
        await _authorized(
          (headers) => _client.post(
            _uri('/api/auth/logout/'),
            headers: headers,
            body: jsonEncode({'refresh': refresh}),
          ),
        );
      } on ApiException {
        // A dead or already revoked token still means signed out.
      }
    }
    _access = null;
    await tokens.clear();
  }

  /// Natural-sounding speech from the server (WAV bytes), or null on any
  /// failure so the caller can fall back to the phone's own voice.
  Future<List<int>?> synthesize(String text, String language) async {
    try {
      Future<http.Response> call() async => _client
          .post(_uri('/api/vision/speak/'),
              headers: _headers(access: await _currentAccess()),
              body: jsonEncode({'text': text, 'language': language}))
          .timeout(const Duration(seconds: 50));
      var response = await call();
      if (response.statusCode == 401 && await _refresh()) {
        response = await call();
      }
      if (response.statusCode != 200 || response.bodyBytes.length < 1000) return null;
      return response.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------- plumbing

  Future<http.Response> _authorized(
    Future<http.Response> Function(Map<String, String> headers) call,
  ) async {
    final access = await _currentAccess();
    var response = await _send(() => call(_headers(access: access)));
    if (response.statusCode == 401) {
      if (await _refresh()) {
        response = await _send(() => call(_headers()));
      }
    }
    _decode(response);
    return response;
  }

  Future<bool> _refresh() async {
    final refresh = await tokens.refresh;
    if (refresh == null) return false;
    try {
      final response = await _send(
        () => _client.post(
          _uri('/api/auth/token/refresh/'),
          headers: _headers(),
          body: jsonEncode({'refresh': refresh}),
        ),
      );
      if (response.statusCode != 200) return false;
      final data = _decode(response);
      final access = data['access'] as String?;
      final rotated = data['refresh'] as String? ?? refresh;
      if (access == null) return false;
      _access = access;
      await tokens.save(access, rotated);
      return true;
    } catch (_) {
      await tokens.clear();
      _access = null;
      return false;
    }
  }

  /// Tell "the phone has no internet" apart from "the server cannot be reached".
  Future<ApiException> _connectionError([Object? cause]) async {
    var online = false;
    try {
      final r = await InternetAddress.lookup('example.com').timeout(const Duration(seconds: 4));
      online = r.isNotEmpty && r.first.rawAddress.isNotEmpty;
    } catch (_) {
      online = false;
    }
    if (!online) {
      return const ApiException('offline', 'No internet connection.', retryable: true);
    }
    return ApiException('server_unreachable', _describe(cause), retryable: true);
  }

  /// Short, secret-free description of why a request failed (type + OS reason).
  String _describe(Object? cause) {
    if (cause == null) return baseUrl;
    var text = cause.toString().replaceAll(RegExp(r'\s+'), ' ');
    if (text.length > 160) text = text.substring(0, 160);
    return '${cause.runtimeType}: $text';
  }

  Future<http.Response> _send(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(const Duration(seconds: 40));
    } on TimeoutException catch (e) {
      throw await _connectionError(e);
    } on SocketException catch (e) {
      throw await _connectionError(e);
    } on http.ClientException catch (e) {
      throw await _connectionError(e);
    } on IOException catch (e) {
      // TLS handshake / certificate problems land here.
      throw await _connectionError(e);
    }
  }

  Future<http.StreamedResponse> _sendStreamed(
    Future<http.StreamedResponse> Function() call,
  ) async {
    try {
      return await call().timeout(const Duration(seconds: 60));
    } on TimeoutException {
      throw const ApiException('ai_timeout', 'The upload timed out.', retryable: true);
    } on SocketException catch (e) {
      throw await _connectionError(e);
    } on http.ClientException catch (e) {
      throw await _connectionError(e);
    } on IOException catch (e) {
      throw await _connectionError(e);
    }
  }

  Map<String, dynamic> _decode(http.Response response) =>
      _handleBody(response.statusCode, response.body);

  Map<String, dynamic> _handleBody(int status, String body) {
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) data = decoded;
    } catch (_) {
      data = null;
    }

    if (status >= 200 && status < 300) {
      if (data == null) {
        throw const ApiException('server_error', 'Unreadable response from the server.',
            retryable: true);
      }
      return data;
    }

    final error = data?['error'];
    if (error is Map<String, dynamic>) {
      throw ApiException(
        error['code'] as String? ?? 'error',
        error['message'] as String? ?? 'Something went wrong.',
        retryable: error['retryable'] as bool? ?? false,
        fields: _fieldErrors(error['details']),
      );
    }
    if (status == 401) {
      throw const ApiException('not_authenticated', 'Sign in again.');
    }
    throw ApiException(
      'server_error',
      'The server returned $status.',
      retryable: status >= 500,
    );
  }
}

/// Picks the image MIME type from the file's magic bytes, then its extension.
MediaType _imageType(List<int> b, String filename) {
  bool starts(List<int> m) => b.length >= m.length && List.generate(m.length, (i) => b[i] == m[i]).every((e) => e);
  if (starts([0xFF, 0xD8, 0xFF])) return MediaType('image', 'jpeg');
  if (starts([0x89, 0x50, 0x4E, 0x47])) return MediaType('image', 'png');
  if (starts([0x52, 0x49, 0x46, 0x46]) && b.length > 12 && b[8] == 0x57) return MediaType('image', 'webp');
  final n = filename.toLowerCase();
  if (n.endsWith('.png')) return MediaType('image', 'png');
  if (n.endsWith('.webp')) return MediaType('image', 'webp');
  return MediaType('image', 'jpeg');
}

/// Reads Django's `{field: [messages]}` details; ignores any other shape.
Map<String, List<String>> _fieldErrors(Object? details) {
  if (details is! Map) return const {};
  final out = <String, List<String>>{};
  details.forEach((key, value) {
    final list = value is List ? value.map((e) => e.toString()).toList() : [value.toString()];
    out[key.toString()] = list;
  });
  return out;
}
