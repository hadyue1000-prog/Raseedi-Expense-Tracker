import 'dart:async';
import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rasidy/core/utils/currency_formatter.dart';
import 'package:rasidy/data/repositories/app_repository.dart';
import 'package:rasidy/data/repositories/local_storage.dart';
import 'package:rasidy/models/chat_message.dart';
import 'package:rasidy/models/transaction_model.dart';
import 'package:rasidy/providers/ai_assistant_provider.dart';
import 'package:rasidy/services/ai_service.dart';
import 'package:rasidy/services/gemini_service.dart';

class _FakeStreamingAiService implements AiService {
  final Stream<String> Function(List<AiChatTurn> history) streamFactory;
  final bool configured;

  _FakeStreamingAiService({
    required this.streamFactory,
    this.configured = true,
  });

  @override
  bool get isConfigured => configured;

  @override
  Future<String> generateContent({
    required String systemInstruction,
    required String prompt,
  }) async =>
      'ok';

  @override
  Stream<String> streamChat({
    required String systemInstruction,
    required List<AiChatTurn> history,
  }) =>
      streamFactory(history);
}

void main() {
  group('GeminiService', () {
    test('does NOT swallow API error message on 400/500 responses', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          jsonEncode({
            'error': {'message': 'Invalid model configuration'},
          }),
          400,
        );
      });

      final service = GeminiService(
        client: mockClient,
        isConfiguredOverride: () => true,
        generateUriBuilder: () => Uri.parse('https://example.test/generate'),
      );

      await expectLater(
        service.generateContent(systemInstruction: 'sys', prompt: 'hi'),
        throwsA(
          isA<AiServiceException>().having(
            (e) => e.message,
            'message',
            contains('Invalid model configuration'),
          ),
        ),
      );
    });

    test('streams SSE chunks AND flushes trailing line without newline',
        () async {
      const sseBody =
          'data: {"candidates":[{"content":{"parts":[{"text":"مرحباً "}]}}]}\n'
          'data: {"candidates":[{"content":{"parts":[{"text":"بك!"}]}}]}';

      final mockClient = MockClient.streaming((request, bodyStream) async {
        return http.StreamedResponse(
          Stream.fromIterable([utf8.encode(sseBody)]),
          200,
        );
      });

      final service = GeminiService(
        client: mockClient,
        isConfiguredOverride: () => true,
        streamUriBuilder: () => Uri.parse('https://example.test/stream'),
      );

      final chunks = await service
          .streamChat(
            systemInstruction: 'sys',
            history: const [AiChatTurn(role: 'user', text: 'أهلاً')],
          )
          .toList();

      expect(chunks.join(), 'مرحباً بك!');
    });
  });

  group('AiAssistantProvider', () {
    late AppRepository repo;
    late AiFinancialContext sampleContext;

    setUp(() {
      repo = AppRepository(InMemoryStorage());
      sampleContext = AiFinancialContext(
        currency: AppCurrency.yer,
        selectedMonth: DateTime(2026, 12),
        monthlyIncome: 50000,
        monthlyExpense: 12000,
        totalBalance: 38000,
        monthlyBudget: 40000,
        spendingByCategory: const {'أكل': 8000, 'مواصلات': 4000},
        recentTransactions: const [],
        expenseCategories: const ['أكل', 'مواصلات', 'أخرى'],
        incomeCategories: const ['مصروف والدين', 'أخرى'],
      );
    });

    test('parses multiple transactions and tolerates String amount safely', () {
      const response = '''
بالعافية! سجلت لك العمليتين:
```json
{
  "transactions": [
    {"type": "expense", "amount": "1500", "category": "أكل", "title": "غداء", "note": "غداء"},
    {"type": "expense", "amount": 300, "category": "مواصلات", "title": "باص", "note": "باص"},
    {"type": "expense", "amount": null, "category": "أخرى"}
  ]
}
```
''';
      final parsed = AiAssistantProvider.parseTransactionsFromResponse(response);
      expect(parsed.length, 2);
      expect(parsed[0].amount, 1500.0);
      expect(parsed[1].amount, 300.0);
      expect(parsed[1].type, TransactionType.expense);
    });

    test('ParsedTransaction rejects zero, negative, or non-numeric amounts', () {
      expect(
        ParsedTransaction.tryFromJson({'amount': 0}, fallbackId: '1'),
        isNull,
      );
      expect(
        ParsedTransaction.tryFromJson({'amount': -50}, fallbackId: '2'),
        isNull,
      );
      expect(
        ParsedTransaction.tryFromJson({'amount': 'غير رقم'}, fallbackId: '3'),
        isNull,
      );
    });

    test('hides JSON fence during streaming and does not crash on clearChat',
        () async {
      final controller = StreamController<String>();
      final fakeService = _FakeStreamingAiService(
        streamFactory: (_) => controller.stream,
      );

      final provider = AiAssistantProvider(repo, aiService: fakeService);
      provider.loadForUser('u1');

      final future = provider.sendMessage(
        'اتغديت ب 1500',
        financialContext: sampleContext,
      );

      controller.add('بالعافية! ');
      await Future<void>.delayed(Duration.zero);
      controller.add('```json\n{"transactions":[{"amount":1500}]}');
      await Future<void>.delayed(Duration.zero);

      // التأكد من إخفاء كود JSON أثناء البث
      expect(provider.messages.last.text.contains('```'), isFalse);

      // مسح المحادثة أثناء البث يجب ألا يسبب RangeError
      await provider.clearChat();
      controller.add('تكملة بعد المسح');
      await controller.close();
      await future;

      expect(provider.messages.length, 1); // رسالة الترحيب فقط
      expect(provider.isLoading, isFalse);
    });

    test('uses offline fallback when AI is not configured', () async {
      final offlineService = _FakeStreamingAiService(
        streamFactory: (_) => const Stream.empty(),
        configured: false,
      );

      final provider = AiAssistantProvider(repo, aiService: offlineService);
      provider.loadForUser('u1');

      await provider.sendMessage(
        'اتغديت ب 1500 ريال',
        financialContext: sampleContext,
      );

      expect(provider.messages.last.isOfflineFallback, isTrue);
      expect(provider.messages.last.parsedTransactions.length, 1);
      expect(provider.messages.last.parsedTransactions.first.amount, 1500);
    });

    test('never sends consecutive user turns after a failed response',
        () async {
      List<AiChatTurn>? capturedHistory;
      int callCount = 0;
      final service = _FakeStreamingAiService(
        streamFactory: (history) {
          callCount++;
          capturedHistory = history;
          if (callCount == 1) {
            return Stream<String>.error(const AiServiceException('انقطع الاتصال'));
          }
          return Stream.value('تم الرد بنجاح');
        },
      );

      final provider = AiAssistantProvider(repo, aiService: service);
      provider.loadForUser('u1');

      // رسالة أولى تفشل (بدون أرقام حتى لا تتحول إلى Offline Fallback)
      await provider.sendMessage('كيف وضعي المالي؟', financialContext: sampleContext);
      expect(provider.messages.last.hasFailed, isTrue);

      // رسالة ثانية جديدة بدون ضغط Retry
      await provider.sendMessage('حلل مصروفاتي', financialContext: sampleContext);
      expect(capturedHistory, isNotNull);
      for (int i = 1; i < capturedHistory!.length; i++) {
        expect(
          capturedHistory![i].role,
          isNot(equals(capturedHistory![i - 1].role)),
        );
      }
      expect(capturedHistory!.last.role, 'user');
    });
  });
}
