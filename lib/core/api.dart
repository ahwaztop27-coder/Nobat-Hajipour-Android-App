import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

class Api {
  Api._();
  static final Api instance = Api._();
  static const String serverBaseUrl = 'https://nobat.hajipourtechnicalservices.ir';
  String get baseUrl => serverBaseUrl;
  final http.Client _client = http.Client();

  // آدرس سرور بخشی از نسخه رسمی برنامه است و برای کاربر قابل تغییر نیست.
  Future<void> loadBaseUrl() async {}

  Uri _uri(String path, [Map<String, String>? query]) {
    final u = Uri.parse('$serverBaseUrl/$path');
    return query == null ? u : u.replace(queryParameters: query);
  }

  Future<http.Response> _getWithRetry(Uri uri, {Map<String, String>? headers}) async {
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        return await _client.get(uri, headers: headers).timeout(const Duration(seconds: 25));
      } on SocketException catch (e) {
        lastError = e;
        if (attempt == 0) await Future<void>.delayed(const Duration(milliseconds: 900));
      } on HttpException catch (e) {
        lastError = e;
        if (attempt == 0) await Future<void>.delayed(const Duration(milliseconds: 900));
      }
    }
    throw ApiException('اتصال به سرور برقرار نشد. اینترنت گوشی و دسترسی برنامه به اینترنت را بررسی کنید. (${lastError ?? 'network error'})');
  }

  Map<String, String> _headers({bool json = false}) {
    return {
      if (json) 'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };
  }

  dynamic _decode(http.Response r) {
    dynamic data;
    try { data = jsonDecode(utf8.decode(r.bodyBytes)); }
    catch (_) { throw ApiException('پاسخ سرور قابل‌خواندن نیست.', r.statusCode); }
    if (r.statusCode < 200 || r.statusCode >= 300) {
      final msg = data is Map ? (data['error'] ?? data['message']) : null;
      throw ApiException(msg?.toString() ?? 'خطای ارتباط با سرور (${r.statusCode})', r.statusCode);
    }
    if (data is Map && data['status'] == 'error') {
      throw ApiException((data['error'] ?? 'درخواست ناموفق بود.').toString(), r.statusCode);
    }
    return data;
  }

  Future<Map<String, dynamic>> getPublicConfig() async {
    final r = await _getWithRetry(_uri('public_config.php'), headers: _headers());
    final d = _decode(r);
    return Map<String, dynamic>.from(d as Map);
  }

  Future<Map<String, dynamic>> getQueue(String date) async {
    final r = await _getWithRetry(_uri('api.php', {'action': 'get_queue', 'date': date}), headers: _headers());
    return Map<String, dynamic>.from(_decode(r) as Map);
  }

  Future<Map<String, dynamic>> createBooking(Map<String, dynamic> body) async {
    final r = await _client.post(_uri('api.php'), headers: _headers(json: true), body: jsonEncode(body)).timeout(const Duration(seconds: 30));
    return Map<String, dynamic>.from(_decode(r) as Map);
  }


}
