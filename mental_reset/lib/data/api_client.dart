import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/result.dart';
import 'token_store.dart';

/// Адрес backend-а по умолчанию. Android-эмулятор: --dart-define=API_URL=http://10.0.2.2:5080
const apiBaseUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:5080');

/// L6: адрес сервера, который можно поменять на экране входа без пересборки APK
/// (на защите у ноутбука с backend-ом свой IP в сети). Хранится в shared_preferences.
class ServerConfig extends ChangeNotifier {
  static const _key = 'api_url';
  String _url = apiBaseUrl;

  String get url => _url;

  Future<void> load() async {
    _url = (await SharedPreferences.getInstance()).getString(_key) ?? apiBaseUrl;
  }

  Future<void> save(String value) async {
    var v = value.trim();
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    if (!v.startsWith('http://') && !v.startsWith('https://')) v = 'http://$v';
    _url = v;
    await (await SharedPreferences.getInstance()).setString(_key, v);
    notifyListeners();
  }
}

/// Общий HTTP-клиент. Три слоя отказа (C8) превращаются в Err(msg):
/// 1) транспорт — нет сети / таймаут;
/// 2) протокол — код ответа не 2xx (401 стирает токен);
/// 3) данные — тело не парсится в ожидаемую модель.
class ApiClient {
  ApiClient(this._tokens,
      {this.onUnauthorized, this.simulateOffline, this.server, http.Client? client})
      : _http = client ?? http.Client();

  final TokenStore _tokens;
  final ServerConfig? server;
  final http.Client _http;
  final void Function()? onUnauthorized;

  /// L6: переключатель «Режим без сети» в Профиле — для демонстрации офлайна
  /// без остановки backend-а. Возвращает ту же ошибку, что и реальный обрыв.
  final bool Function()? simulateOffline;

  Future<Result<T>> send<T>(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    required T Function(dynamic json) parse,
  }) async {
    if (simulateOffline?.call() ?? false) {
      return const Err('No network (simulated)', offline: true);
    }
    final uri = Uri.parse('${server?.url ?? apiBaseUrl}$path').replace(queryParameters: query);
    final headers = {
      'Content-Type': 'application/json',
      if (_tokens.token != null) 'Authorization': 'Bearer ${_tokens.token}',
    };

    final http.Response res;
    try {
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) req.body = jsonEncode(body);
      res = await http.Response.fromStream(
          await _http.send(req).timeout(const Duration(seconds: 8)));
    } on TimeoutException {
      return const Err('Server is not responding (timeout)', offline: true);
    } catch (_) {
      return const Err('Cannot reach the server. Make sure the backend is running.', offline: true);
    }

    if (res.statusCode == 401) {
      await _tokens.clear();
      onUnauthorized?.call();
      return const Err('Session expired, please sign in again');
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      return Err(_errorText(res));
    }

    try {
      final decoded = res.body.isEmpty ? null : jsonDecode(utf8.decode(res.bodyBytes));
      return Ok(parse(decoded));
    } catch (_) {
      return const Err('Invalid server response');
    }
  }

  String _errorText(http.Response res) {
    try {
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      if (j is Map && j['error'] is String) return '${j['error']} (HTTP ${res.statusCode})';
    } catch (_) {}
    return 'Server error (HTTP ${res.statusCode})';
  }
}
