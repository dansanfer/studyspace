import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiUnauthorizedException implements Exception {
  final String message;
  const ApiUnauthorizedException([this.message = 'Sessão expirada']);
}

class ApiClient {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );
  static const Duration _timeout = Duration(seconds: 12);

  String? _token;

  void setToken(String? token) {
    _token = token;
  }

  bool get hasToken => _token != null && _token!.isNotEmpty;

  void _validateUri(Uri uri) {
    if (!kReleaseMode) return;
    if (uri.scheme != 'https') {
      throw Exception('Conexão insegura bloqueada em produção.');
    }
  }

  Map<String, String> _headers({bool jsonBody = true}) {
    final headers = <String, String>{
      'Accept': 'application/json',
    };
    if (jsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (hasToken) {
      headers['Authorization'] = 'Bearer $_token';
    }
    return headers;
  }

  dynamic _parseResponse(http.Response res) {
    if (res.statusCode == 401) {
      throw const ApiUnauthorizedException();
    }
    if (res.statusCode == 204) {
      return null;
    }

    final decoded = res.body.isNotEmpty ? jsonDecode(res.body) : null;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final detail = decoded is Map && decoded['detail'] != null
          ? decoded['detail'].toString()
          : 'Erro na comunicação com o servidor (${res.statusCode})';
      throw Exception(detail);
    }
    return decoded;
  }

  Future<dynamic> get(String path) async {
    if (!hasToken) throw const ApiUnauthorizedException('Não autenticado');
    final uri = Uri.parse('$baseUrl$path');
    _validateUri(uri);
    final res =
        await http.get(uri, headers: _headers(jsonBody: false)).timeout(_timeout);
    return _parseResponse(res);
  }

  Future<dynamic> post(
    String path,
    Map<String, dynamic> body, {
    bool requiresAuth = true,
  }) async {
    if (requiresAuth && !hasToken) {
      throw const ApiUnauthorizedException('Não autenticado');
    }
    final uri = Uri.parse('$baseUrl$path');
    _validateUri(uri);
    final res = await http
        .post(uri, headers: _headers(jsonBody: true), body: jsonEncode(body))
        .timeout(_timeout);
    return _parseResponse(res);
  }

  Future<dynamic> put(String path, Map<String, dynamic> body) async {
    if (!hasToken) throw const ApiUnauthorizedException('Não autenticado');
    final uri = Uri.parse('$baseUrl$path');
    _validateUri(uri);
    final res = await http
        .put(uri, headers: _headers(jsonBody: true), body: jsonEncode(body))
        .timeout(_timeout);
    return _parseResponse(res);
  }

  Future<dynamic> patch(String path, Map<String, dynamic> body) async {
    if (!hasToken) throw const ApiUnauthorizedException('Não autenticado');
    final uri = Uri.parse('$baseUrl$path');
    _validateUri(uri);
    final res = await http
        .patch(uri, headers: _headers(jsonBody: true), body: jsonEncode(body))
        .timeout(_timeout);
    return _parseResponse(res);
  }

  Future<void> delete(String path) async {
    if (!hasToken) throw const ApiUnauthorizedException('Não autenticado');
    final uri = Uri.parse('$baseUrl$path');
    _validateUri(uri);
    final res = await http
        .delete(uri, headers: _headers(jsonBody: false))
        .timeout(_timeout);
    _parseResponse(res);
  }
}