import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:chessdex/i18n/i18n.dart';

/// The system-prompt line telling the model to answer in [language] (the
/// player's, by default). Null for English, where prompts need nothing more.
/// Moves stay in English SAN: the app shows them in local letters.
String? replyLanguageNote([AppLanguage? language]) {
  final name = switch (language ?? I18n.instance.language) {
    AppLanguage.en => null,
    AppLanguage.zhHans => 'Simplified Chinese',
    AppLanguage.zhHant => 'Traditional Chinese',
    AppLanguage.fr => 'French',
    AppLanguage.ru => 'Russian',
    AppLanguage.es => 'Spanish',
  };
  if (name == null) return null;
  return 'Reply in $name, in plain everyday $name, whatever language the '
      'rest of this prompt is in. Keep square names as they are (like e4). '
      'Write chess moves in standard algebraic notation with English piece '
      'letters.';
}

/// Minimal Agnes AI chat client (OpenAI-compatible Chat Completions).
/// Every failure returns null so callers fall back to built-in lines.
/// The system prompt gets [replyLanguageNote] appended for a player who
/// isn't reading English.
class AgnesClient {
  AgnesClient({
    this.baseUrl = 'https://apihub.agnes-ai.com/v1',
    this.model = 'agnes-3.0-flash',
    this.timeout = const Duration(seconds: 15),
  });

  final String baseUrl;
  final String model;
  final Duration timeout;

  Future<String?> complete({
    required String apiKey,
    required String system,
    required String user,
    int maxTokens = 90,
    double temperature = 0.8,
  }) async {
    final language = replyLanguageNote();
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client
          .postUrl(Uri.parse('$baseUrl/chat/completions'))
          .timeout(timeout);
      req.headers
        ..set(HttpHeaders.authorizationHeader, 'Bearer $apiKey')
        ..contentType = ContentType.json;
      req.write(
        jsonEncode({
          'model': model,
          // Chinese and Cyrillic text costs more tokens per word.
          'max_tokens': language == null ? maxTokens : maxTokens * 2,
          'temperature': temperature,
          'messages': [
            {
              'role': 'system',
              'content': language == null ? system : '$system\n$language',
            },
            {'role': 'user', 'content': user},
          ],
        }),
      );
      final res = await req.close().timeout(timeout);
      final body = await res.transform(utf8.decoder).join().timeout(timeout);
      if (res.statusCode != 200) {
        debugPrint('Agnes ${res.statusCode}');
        return null;
      }
      final json = jsonDecode(body) as Map<String, dynamic>;
      final choices = json['choices'] as List?;
      if (choices == null || choices.isEmpty) return null;
      final msg = (choices.first as Map)['message'] as Map?;
      final text = msg?['content'];
      return text is String ? text : null;
    } catch (e) {
      debugPrint('Agnes request failed: ${e.runtimeType}');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// True if [apiKey] is accepted, false if rejected, null if unreachable.
  Future<bool?> verify(String apiKey) async {
    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final req = await client
          .getUrl(Uri.parse('$baseUrl/models'))
          .timeout(timeout);
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $apiKey');
      final res = await req.close().timeout(timeout);
      await res.drain<void>();
      if (res.statusCode == 200) return true;
      if (res.statusCode == 401 || res.statusCode == 403) return false;
      return null;
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
