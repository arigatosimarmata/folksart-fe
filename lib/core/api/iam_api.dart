import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

typedef Json = Map<String, dynamic>;

Json object(Object? value) => value is Map<String, dynamic> ? value : const {};

List<Json> records(Object? value) =>
    value is List ? value.whereType<Json>().toList() : const [];

class IamFailure implements Exception {
  const IamFailure(
    this.status,
    this.code,
    this.message,
    this.data,
    this.retryAfter,
  );

  final int status;
  final String code;
  final String message;
  final Json data;
  final int? retryAfter;

  @override
  String toString() => message;
}

class IamApi extends ChangeNotifier {
  IamApi(this._http);

  static const enabled = kIsWeb && bool.fromEnvironment('FOLKSART_API');
  static final instance = IamApi(
    Dio(
      BaseOptions(
        baseUrl: kIsWeb ? '/bff/v1' : '',
        receiveTimeout: const Duration(seconds: 25),
      ),
    ),
  );

  final Dio _http;
  Json? _actor;
  Future<void>? _loadingActor;
  bool _initialized = false;

  Json? get actor => _actor;
  bool get workforce => ['workforce', 'internal'].contains(
    (actor?['userType'] ?? actor?['actorType'] ?? '').toString().toLowerCase(),
  );

  Future<void> initialize() => _initialized
      ? Future.value()
      : (_loadingActor ??= syncActor().catchError((Object _) {}).whenComplete(
          () {
            _initialized = true;
            _loadingActor = null;
          },
        ));

  Future<void> syncActor() async {
    try {
      _actor = object(await request('GET', '/auth/me'));
      notifyListeners();
    } on IamFailure catch (failure) {
      if (failure.status != 401) rethrow;
      _actor = null;
      notifyListeners();
    }
  }

  Future<void> authenticate(String path, Json body, {String? key}) async {
    await request('POST', path, body: body, key: key);
    await syncActor();
    if (_actor == null) {
      throw const IamFailure(
        401,
        'UNAUTHORIZED',
        'The sign-in session could not be established.',
        {},
        null,
      );
    }
  }

  Future<void> logout() async {
    await request('POST', '/auth/logout');
    _actor = null;
    notifyListeners();
  }

  void clearActor() {
    _actor = null;
    notifyListeners();
  }

  @visibleForTesting
  Future<dynamic> Function(
    String method,
    String path, {
    Object? body,
    String? key,
    bool shortRevoke,
    Json? query,
  })?
  requestOverride;

  @visibleForTesting
  Future<dynamic> Function(
    String path,
    Uint8List bytes, {
    String contentType,
  })?
  uploadBytesOverride;

  @visibleForTesting
  void setActorForTest(Json? actor) {
    _actor = actor;
    _initialized = true;
    notifyListeners();
  }

  Future<dynamic> uploadBytes(
    String path,
    Uint8List bytes, {
    String contentType = 'application/octet-stream',
  }) async {
    if (uploadBytesOverride != null) {
      return uploadBytesOverride!(path, bytes, contentType: contentType);
    }
    try {
      final result = await _http.request<Object?>(
        path,
        data: bytes,
        options: Options(
          method: 'PUT',
          validateStatus: (_) => true,
          headers: {'Content-Type': contentType},
        ),
      );
      final envelope = object(result.data);
      final status = result.statusCode ?? 503;
      if (status >= 200 && status < 300) return envelope['data'];
      throw IamFailure(
        status,
        envelope['code']?.toString() ?? 'HTTP_$status',
        envelope['message']?.toString() ?? 'Upload failed.',
        object(envelope['data']),
        int.tryParse(result.headers.value('retry-after') ?? ''),
      );
    } on DioException {
      throw const IamFailure(
        503,
        'SERVICE_UNAVAILABLE',
        'Unable to reach FolksArt. Check your connection and try again.',
        {},
        null,
      );
    }
  }

  Future<dynamic> request(
    String method,
    String path, {
    Object? body,
    String? key,
    bool shortRevoke = false,
    Json? query,
  }) async {
    if (requestOverride != null) {
      return requestOverride!(
        method,
        path,
        body: body,
        key: key,
        shortRevoke: shortRevoke,
        query: query,
      );
    }
    try {
      final result = await _http.request<Object?>(
        path,
        data: body,
        queryParameters: query,
        options: Options(
          method: method,
          validateStatus: (_) => true,
          headers: {
            'Idempotency-Key': ?key,
            if (shortRevoke) 'X-FolksArt-Device-Revoke': '1',
          },
        ),
      );
      final envelope = object(result.data);
      final status = result.statusCode ?? 503;
      if (status >= 200 && status < 300) return envelope['data'];
      if (envelope['code'] == 'SESSION_EXPIRED' && _actor != null) {
        _actor = null;
        notifyListeners();
      }
      throw IamFailure(
        status,
        envelope['code']?.toString() ?? 'HTTP_$status',
        envelope['message']?.toString() ??
            'The request could not be completed.',
        object(envelope['data']),
        int.tryParse(result.headers.value('retry-after') ?? ''),
      );
    } on DioException {
      throw const IamFailure(
        503,
        'SERVICE_UNAVAILABLE',
        'Unable to reach FolksArt. Check your connection and try again.',
        {},
        null,
      );
    }
  }
}

String actionKey() => const Uuid().v4();
