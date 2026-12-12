import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'ai_service.dart';

/// تنفيذ خدمة Gemini API مع دعم:
/// - حقن `http.Client` لسهولة الاختبار.
/// - المحادثات متعددة الأدوار (Multi-turn) و`systemInstruction`.
/// - توافق كامل مع الويب (بدون استيراد `dart:io`).
/// - تفريغ الـ Buffer بالكامل في نهاية البث ومعالجة أخطاء الـ API بدقة.
class GeminiService implements AiService {
  final http.Client? _injectedClient;
  final Duration timeout;
  final int maxRetries;
  final bool Function()? _isConfiguredOverride;
  final Uri Function()? _generateUriBuilder;
  final Uri Function()? _streamUriBuilder;

  GeminiService({
    http.Client? client,
    this.timeout = const Duration(seconds: 30),
    this.maxRetries = 3,
    bool Function()? isConfiguredOverride,
    Uri Function()? generateUriBuilder,
    Uri Function()? streamUriBuilder,
  })  : _injectedClient = client,
        _isConfiguredOverride = isConfiguredOverride,
        _generateUriBuilder = generateUriBuilder,
        _streamUriBuilder = streamUriBuilder;

  @override
  bool get isConfigured =>
      _isConfiguredOverride?.call() ?? ApiConfig.isConfigured;

  Map<String, dynamic> _buildRequestBody({
    required String systemInstruction,
    required List<AiChatTurn> history,
  }) {
    return {
      'systemInstruction': {
        'parts': [
          {'text': systemInstruction},
        ],
      },
      'contents': history
          .map(
            (turn) => {
              'role': turn.role,
              'parts': [
                {'text': turn.text},
              ],
            },
          )
          .toList(),
      'generationConfig': {
        'temperature': 0.6,
        'maxOutputTokens': 4096,
      },
    };
  }

  @override
  Future<String> generateContent({
    required String systemInstruction,
    required String prompt,
  }) async {
    if (!isConfigured) {
      throw const AiServiceException(
        'لم يتم إعداد اتصال الذكاء الاصطناعي. يمكنك ضبطه من الإعدادات.',
      );
    }

    final url = _generateUriBuilder?.call() ?? ApiConfig.buildGenerateUri();
    final body = jsonEncode(
      _buildRequestBody(
        systemInstruction: systemInstruction,
        history: [AiChatTurn(role: 'user', text: prompt)],
      ),
    );

    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;

    try {
      http.Response? response;
      int attempt = 0;

      while (attempt < maxRetries) {
        try {
          response = await client
              .post(
                url,
                headers: const {'Content-Type': 'application/json'},
                body: body,
              )
              .timeout(timeout);
          break;
        } on TimeoutException {
          attempt++;
          if (attempt >= maxRetries) {
            throw const AiServiceException(
              'انتهى وقت الاتصال. تأكد من جودة اتصالك بالإنترنت.',
            );
          }
          await Future<void>.delayed(Duration(seconds: attempt * 2));
        } on http.ClientException {
          attempt++;
          if (attempt >= maxRetries) {
            throw const AiServiceException(
              'تعذّر الاتصال بالخادم. تحقق من اتصالك بالإنترنت.',
            );
          }
          await Future<void>.delayed(Duration(seconds: attempt * 2));
        }
      }

      if (response == null) {
        throw const AiServiceException('فشل الاتصال. يرجى التحقق من الشبكة.');
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final text = _extractCandidateText(data);
        if (text != null && text.isNotEmpty) return text;
        throw const AiServiceException('لم يتم استلام رد من المساعد الذكي.');
      }

      throw AiServiceException(_extractErrorMessage(response.statusCode, response.body));
    } on AiServiceException {
      rethrow;
    } catch (e) {
      throw AiServiceException('حدث خطأ غير متوقع: $e');
    } finally {
      if (ownsClient) client.close();
    }
  }

  @override
  Stream<String> streamChat({
    required String systemInstruction,
    required List<AiChatTurn> history,
  }) async* {
    if (!isConfigured) {
      throw const AiServiceException(
        'لم يتم إعداد اتصال الذكاء الاصطناعي. يمكنك ضبطه من الإعدادات.',
      );
    }

    final url = _streamUriBuilder?.call() ?? ApiConfig.buildStreamUri();
    final body = jsonEncode(
      _buildRequestBody(
        systemInstruction: systemInstruction,
        history: history,
      ),
    );

    final client = _injectedClient ?? http.Client();
    final ownsClient = _injectedClient == null;

    try {
      final request = http.Request('POST', url)
        ..headers['Content-Type'] = 'application/json'
        ..body = body;

      final streamedResponse = await client.send(request).timeout(timeout);

      if (streamedResponse.statusCode != 200) {
        final errorBody =
            await streamedResponse.stream.transform(utf8.decoder).join();
        throw AiServiceException(
          _extractErrorMessage(streamedResponse.statusCode, errorBody),
        );
      }

      String buffer = '';
      await for (final chunk in streamedResponse.stream
          .transform(utf8.decoder)
          .timeout(timeout)) {
        buffer += chunk;
        final lines = buffer.split('\n');
        buffer = lines.last;

        for (int i = 0; i < lines.length - 1; i++) {
          final text = _parseSseLine(lines[i]);
          if (text != null && text.isNotEmpty) {
            yield text;
          }
        }
      }

      // تفريغ أي سطر أخير متبقٍ لم ينتهِ بـ \n
      if (buffer.trim().isNotEmpty) {
        final trailing = _parseSseLine(buffer);
        if (trailing != null && trailing.isNotEmpty) {
          yield trailing;
        }
      }
    } on AiServiceException {
      rethrow;
    } on TimeoutException {
      throw const AiServiceException(
        'انتهى وقت الاتصال. تأكد من جودة اتصالك بالإنترنت.',
      );
    } on http.ClientException {
      throw const AiServiceException(
        'لا يوجد اتصال بالإنترنت أو تعذّر الوصول للخادم.',
      );
    } catch (e) {
      throw AiServiceException('تعذّر إكمال الاتصال: $e');
    } finally {
      if (ownsClient) client.close();
    }
  }

  static String? _parseSseLine(String rawLine) {
    final line = rawLine.trim();
    if (!line.startsWith('data:')) return null;
    final jsonStr = line.substring(5).trim();
    if (jsonStr.isEmpty || jsonStr == '[DONE]') return null;
    try {
      final data = jsonDecode(jsonStr);
      return _extractCandidateText(data);
    } catch (_) {
      return null;
    }
  }

  static String? _extractCandidateText(dynamic data) {
    if (data is! Map) return null;
    final candidates = data['candidates'];
    if (candidates is! List || candidates.isEmpty) return null;
    final first = candidates.first;
    if (first is! Map) return null;
    final content = first['content'];
    if (content is! Map) return null;
    final parts = content['parts'];
    if (parts is! List || parts.isEmpty) return null;
    final buffer = StringBuffer();
    for (final part in parts) {
      if (part is Map && part['text'] is String) {
        buffer.write(part['text'] as String);
      }
    }
    return buffer.isEmpty ? null : buffer.toString();
  }

  /// استخراج رسالة الخطأ الفعلية من استجابة API دون ابتلاعها.
  static String _extractErrorMessage(int statusCode, String responseBody) {
    if (statusCode == 429) {
      return 'تجاوزت حد الاستخدام المجاني مؤقتاً. يرجى المحاولة بعد قليل.';
    }
    if (statusCode == 401 || statusCode == 403) {
      return 'مفتاح الـ API غير صالح أو لا يملك الصلاحية. تحقق منه في الإعدادات.';
    }

    String? apiMessage;
    try {
      final decoded = jsonDecode(responseBody);
      if (decoded is Map && decoded['error'] is Map) {
        final msg = decoded['error']['message'];
        if (msg is String && msg.trim().isNotEmpty) {
          apiMessage = msg.trim();
        }
      }
    } catch (_) {
      // جسم الاستجابة ليس JSON
    }

    return apiMessage ?? 'حدث خطأ في الاتصال (كود: $statusCode).';
  }
}

class AiServiceException implements Exception {
  final String message;

  const AiServiceException(this.message);

  @override
  String toString() => message;
}
