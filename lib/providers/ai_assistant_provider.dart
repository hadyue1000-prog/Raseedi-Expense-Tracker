import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import '../data/repositories/app_repository.dart';
import '../models/chat_message.dart';
import '../models/transaction_model.dart';
import '../services/ai_service.dart';
import '../services/gemini_service.dart';
import '../services/offline_transaction_parser.dart';

/// سياق مالي شامل يُمرّر للمساعد الذكي ليعطي إجابات دقيقة دون هلوسة.
class AiFinancialContext {
  final AppCurrency currency;
  final bool isArabic;
  final DateTime selectedMonth;
  final double monthlyIncome;
  final double monthlyExpense;
  final double totalBalance;
  final double monthlyBudget;
  final Map<String, double> spendingByCategory;
  final List<TransactionModel> recentTransactions;
  final List<String> expenseCategories;
  final List<String> incomeCategories;

  const AiFinancialContext({
    required this.currency,
    this.isArabic = true,
    required this.selectedMonth,
    required this.monthlyIncome,
    required this.monthlyExpense,
    required this.totalBalance,
    required this.monthlyBudget,
    required this.spendingByCategory,
    required this.recentTransactions,
    required this.expenseCategories,
    required this.incomeCategories,
  });
}

/// مزوّد المساعد المالي الذكي:
/// - محادثة متعددة الأدوار (بذاكرة) ومحفوظة محلياً.
/// - إخفاء كتلة JSON أثناء البث المباشر.
/// - دعم استخراج عدة عمليات في رسالة واحدة.
/// - حماية تامة ضد تداخل الطلبات أو مسح المحادثة أثناء البث (لا RangeError).
/// - محلل محلي احتياطي يعمل بدون إنترنت عند انقطاع الاتصال أو غياب المفتاح.
class AiAssistantProvider extends ChangeNotifier {
  final AppRepository _repository;
  final AiService _aiService;
  static const _uuid = Uuid();

  String _userId = 'guest';
  bool _isLoading = false;
  String _errorMessage = '';
  List<ChatMessage> _messages = [];

  // عداد أجيال الطلبات لمنع تعديل القائمة بعد clearChat أو reset أثناء بث جارٍ
  int _requestEpoch = 0;

  String _lastUserText = '';
  AiFinancialContext? _lastContext;

  AiAssistantProvider(
    this._repository, {
    AiService? aiService,
  }) : _aiService = aiService ?? GeminiService();

  bool get isLoading => _isLoading;
  String get errorMessage => _errorMessage;
  bool get isAiConfigured => _aiService.isConfigured;
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  void loadForUser(String userId) {
    _requestEpoch++;
    _isLoading = false;
    _errorMessage = '';
    _userId = userId;
    _messages = _repository.loadChatMessages(userId);
    if (_messages.isEmpty) {
      _messages = [_buildWelcomeMessage()];
    }
    notifyListeners();
  }

  void reset() {
    _requestEpoch++;
    _isLoading = false;
    _errorMessage = '';
    _userId = 'guest';
    _messages = [];
    _lastUserText = '';
    _lastContext = null;
    notifyListeners();
  }

  void ensureWelcomeMessage({bool isArabic = true}) {
    if (_messages.isEmpty) {
      _messages = [_buildWelcomeMessage(isArabic: isArabic)];
      notifyListeners();
    }
  }

  ChatMessage _buildWelcomeMessage({bool isArabic = true}) {
    return ChatMessage(
      id: _uuid.v4(),
      text: isArabic
          ? 'أهلاً بك في رصيدي! أنا مساعدك المالي الذكي.\n'
              'أخبرني بما صرفته أو استلمته باللهجة العادية (مثلاً: «اتغديت ب 1500 وركبت باص ب 300») '
              'وسأجهّزها لك للحفظ فوراً، أو اسألني لتحليل مصروفاتك هذا الشهر.'
          : 'Welcome to Rasidy! I am your smart financial assistant.\n'
              'Tell me what you spent or received naturally (e.g. "Spent 1500 on lunch and 300 on bus") '
              'and I will prepare it to save, or ask me to analyze your monthly spending.',
      isUser: false,
    );
  }

  Future<void> sendMessage(
    String userText, {
    required AiFinancialContext financialContext,
  }) async {
    final trimmed = userText.trim();
    if (trimmed.isEmpty || _isLoading) return;

    _lastUserText = trimmed;
    _lastContext = financialContext;

    final int currentEpoch = ++_requestEpoch;

    // 1. إضافة رسالة المستخدم
    final userMsg = ChatMessage(
      id: _uuid.v4(),
      text: trimmed,
      isUser: true,
    );
    _messages = [..._messages, userMsg];
    _isLoading = true;
    _errorMessage = '';
    notifyListeners();

    // 2. إذا لم يكن الذكاء الاصطناعي مضبوطاً، نفعّل المحلل المحلي مباشرة
    if (!_aiService.isConfigured) {
      await _respondWithOfflineFallback(trimmed, financialContext, currentEpoch);
      return;
    }

    // 3. بناء سجل المحادثة (آخر 10 رسائل صالحة)
    final history = _buildHistoryForApi();
    final systemInstruction = _buildSystemInstruction(financialContext);

    final aiMsgId = _uuid.v4();
    _messages = [
      ..._messages,
      ChatMessage(id: aiMsgId, text: '', isUser: false),
    ];
    notifyListeners();

    try {
      final buffer = StringBuffer();

      await for (final chunk in _aiService.streamChat(
        systemInstruction: systemInstruction,
        history: history,
      )) {
        // إذا مسح المستخدم المحادثة أو سجّل خروجاً أثناء البث، نتوقف بأمان
        if (currentEpoch != _requestEpoch) return;

        buffer.write(chunk);
        final visibleText = _stripJsonForDisplay(buffer.toString());
        _updateMessageById(
          aiMsgId,
          (msg) => msg.copyWith(text: visibleText),
        );
        notifyListeners();
      }

      if (currentEpoch != _requestEpoch) return;

      final fullResponse = buffer.toString();
      final extracted = parseTransactionsFromResponse(fullResponse);
      final cleanText = _stripJsonFinal(fullResponse);

      _updateMessageById(
        aiMsgId,
        (msg) => msg.copyWith(
          text: cleanText.isEmpty && extracted.isNotEmpty
              ? 'جهّزت لك العمليات التالية، راجعها واضغط حفظ:'
              : cleanText,
          parsedTransactions: extracted,
        ),
      );
      await _repository.saveChatMessages(_userId, _messages);
    } catch (e) {
      if (currentEpoch != _requestEpoch) return;

      // محاولة الاستخراج المحلي الاحتياطي عند فشل الاتصال بالإنترنت
      final offlineParsed = OfflineTransactionParser.parse(
        trimmed,
        availableExpenseCategories: financialContext.expenseCategories,
        availableIncomeCategories: financialContext.incomeCategories,
      );

      final errText = e.toString().replaceFirst('Exception: ', '');
      _errorMessage = errText;

      if (offlineParsed.isNotEmpty) {
        _updateMessageById(
          aiMsgId,
          (msg) => msg.copyWith(
            text:
                'تعذّر الاتصال بالإنترنت ($errText)، لكنني تعرّفت على العمليات محلياً دون إنترنت! يمكنك مراجعتها وحفظها الآن:',
            parsedTransactions: offlineParsed,
            isOfflineFallback: true,
            hasFailed: false,
          ),
        );
        await _repository.saveChatMessages(_userId, _messages);
      } else {
        _updateMessageById(
          aiMsgId,
          (msg) => msg.copyWith(
            text: errText,
            hasFailed: true,
          ),
        );
      }
    } finally {
      if (currentEpoch == _requestEpoch) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _respondWithOfflineFallback(
    String userText,
    AiFinancialContext ctx,
    int epoch,
  ) async {
    final parsed = OfflineTransactionParser.parse(
      userText,
      availableExpenseCategories: ctx.expenseCategories,
      availableIncomeCategories: ctx.incomeCategories,
    );

    final replyText = parsed.isNotEmpty
        ? (ctx.isArabic
            ? 'تم التحليل محلياً (بدون اتصال Gemini). راجع التفاصيل واضغط «حفظ»:'
            : 'Parsed locally (offline mode). Review and tap Save:')
        : (ctx.isArabic
            ? 'المساعد السحابي غير مفعّل حالياً، ولم أجد مبلغاً في رسالتك لتسجيله محلياً.\n'
                'جرّب كتابة عملية تحتوي على رقم (مثل: «اتغديت ب 1500») أو أضف إعدادات Gemini من شاشة الإعدادات.'
            : 'Cloud AI is not configured yet, and no amount was detected to log offline.\n'
                'Try writing a transaction with a number (e.g. "Lunch 1500") or configure Gemini in Settings.');

    if (epoch != _requestEpoch) return;

    _messages = [
      ..._messages,
      ChatMessage(
        id: _uuid.v4(),
        text: replyText,
        isUser: false,
        parsedTransactions: parsed,
        isOfflineFallback: true,
      ),
    ];
    _isLoading = false;
    notifyListeners();
    await _repository.saveChatMessages(_userId, _messages);
  }

  Future<void> retryLastMessage() async {
    if (_isLoading || _lastUserText.isEmpty || _lastContext == null) return;

    final next = [..._messages];
    if (next.isNotEmpty && !next.last.isUser && next.last.hasFailed) {
      next.removeLast();
    }
    if (next.isNotEmpty && next.last.isUser) {
      next.removeLast();
    }
    _messages = next;
    notifyListeners();

    await sendMessage(_lastUserText, financialContext: _lastContext!);
  }

  Future<void> clearChat({bool isArabic = true}) async {
    _requestEpoch++;
    _isLoading = false;
    _errorMessage = '';
    _lastUserText = '';
    _messages = [_buildWelcomeMessage(isArabic: isArabic)];
    await _repository.saveChatMessages(_userId, _messages);
    notifyListeners();
  }

  Future<void> markTransactionAsSaved({
    required String messageId,
    required String parsedTransactionId,
  }) async {
    _updateMessageById(messageId, (msg) {
      final updatedList = msg.parsedTransactions.map((t) {
        if (t.id == parsedTransactionId) {
          return t.copyWith(isSaved: true);
        }
        return t;
      }).toList();
      return msg.copyWith(parsedTransactions: updatedList);
    });
    await _repository.saveChatMessages(_userId, _messages);
    notifyListeners();
  }

  void _updateMessageById(
    String id,
    ChatMessage Function(ChatMessage) transform,
  ) {
    final index = _messages.indexWhere((m) => m.id == id);
    if (index == -1) return;
    final next = [..._messages];
    next[index] = transform(next[index]);
    _messages = next;
  }

  List<AiChatTurn> _buildHistoryForApi() {
    // نستبعد الرسائل الفاشلة أو الفارغة ونأخذ آخر 10 أدوار مع ضمان تناوب user/model الصارم
    final valid = _messages
        .where((m) => !m.hasFailed && m.text.trim().isNotEmpty)
        .toList();
    final recent =
        valid.length > 10 ? valid.sublist(valid.length - 10) : valid;

    // Gemini يتطلب أن تبدأ المحادثة برسالة user وأن تتناوب الأدوار دون تكرار متتالٍ
    final startIndex = recent.indexWhere((m) => m.isUser);
    if (startIndex == -1) return const [];

    final normalized = <AiChatTurn>[];
    for (final m in recent.sublist(startIndex)) {
      final role = m.isUser ? 'user' : 'model';
      if (normalized.isNotEmpty && normalized.last.role == role) {
        // دمج الرسالتين المتتاليتين من نفس الدور لتفادي خطأ HTTP 400 من Gemini
        final prev = normalized.removeLast();
        normalized.add(AiChatTurn(role: role, text: '${prev.text}\n${m.text}'));
      } else {
        normalized.add(AiChatTurn(role: role, text: m.text));
      }
    }
    return normalized;
  }

  String _buildSystemInstruction(AiFinancialContext ctx) {
    final cur = ctx.currency.localizedSymbol(ctx.isArabic);
    final monthLabel =
        DateFormatter.formatMonthYear(ctx.selectedMonth, isArabic: ctx.isArabic);
    final budgetUsage = ctx.monthlyBudget > 0
        ? '${((ctx.monthlyExpense / ctx.monthlyBudget) * 100).toStringAsFixed(1)}%'
        : (ctx.isArabic ? 'لم تُحدد ميزانية بعد' : 'No budget set');

    final categoriesBreakdown = ctx.spendingByCategory.isEmpty
        ? (ctx.isArabic ? 'لا توجد مصروفات هذا الشهر بعد.' : 'No expenses this month yet.')
        : ctx.spendingByCategory.entries
            .map(
              (e) =>
                  '- ${e.key}: ${CurrencyFormatter.formatNumber(e.value)} $cur',
            )
            .join('\n');

    final recentList = ctx.recentTransactions.isEmpty
        ? (ctx.isArabic ? 'لا توجد عمليات مسجلة بعد.' : 'No transactions recorded yet.')
        : ctx.recentTransactions.take(8).map((t) {
            final sign = t.type == TransactionType.income ? '+' : '-';
            return '- [${DateFormatter.formatShortDate(t.date, isArabic: ctx.isArabic)}] ${t.title} (${t.category}): $sign${CurrencyFormatter.formatNumber(t.amount)} $cur';
          }).join('\n');

    final langDirective = ctx.isArabic
        ? 'التزم بالإجابة باللغة العربية بأسلوب مختصر ومفيد.'
        : 'Respond concisely and helpfully in English.';

    return '''
أنت «رصيدي» (Rasidy)، مساعد مالي ذكي وعملي تساعد المستخدم على متابعة مصروفاته وميزانيته بدقة.
$langDirective
استند في إجاباتك على البيانات الحقيقية أدناه فقط ولا تخترع أرقاماً غير موجودة.

بيانات المستخدم لشهر ($monthLabel) بعملة (${ctx.currency.localizedFullName(ctx.isArabic)} / $cur):
- الرصيد الإجمالي الحالي: ${CurrencyFormatter.formatNumber(ctx.totalBalance)} $cur
- دخل هذا الشهر: ${CurrencyFormatter.formatNumber(ctx.monthlyIncome)} $cur
- مصروفات هذا الشهر: ${CurrencyFormatter.formatNumber(ctx.monthlyExpense)} $cur
- الميزانية الشهرية: ${CurrencyFormatter.formatNumber(ctx.monthlyBudget)} $cur (نسبة الاستهلاك: $budgetUsage)

توزيع مصروفات هذا الشهر حسب التصنيف:
$categoriesBreakdown

آخر العمليات المسجلة:
$recentList

تصنيفات المصروفات المتاحة (استخدم الاسم المخزن بالضبط في حقل category): ${ctx.expenseCategories.join(', ')}
تصنيفات الدخل المتاحة (استخدم الاسم المخزن بالضبط في حقل category): ${ctx.incomeCategories.join(', ')}

قواعد تسجيل العمليات:
إذا ذكرت رسالة المستخدم عملية مالية واحدة أو أكثر، اكتب رداً قصيراً ثم أضف في نهاية الرد كتلة JSON واحدة فقط بالتنسيق التالي:
```json
{
  "transactions": [
    {
      "type": "expense",
      "amount": 1500,
      "category": "أكل",
      "title": "غداء",
      "note": "اتغديت ب 1500"
    }
  ]
}
```
إذا لم تتضمن الرسالة تسجيل عملية مالية جديدة، لا تضف أي JSON نهائياً.
''';
  }

  /// إخفاء كتلة JSON أثناء البث المباشر كي لا تظهر الأكواد أمام المستخدم.
  static String _stripJsonForDisplay(String raw) {
    final fenceIndex = raw.indexOf('```');
    if (fenceIndex == -1) return raw;
    return raw.substring(0, fenceIndex).trimRight();
  }

  static String _stripJsonFinal(String raw) {
    return raw
        .replaceAll(RegExp(r'```(?:json)?[\s\S]*?```'), '')
        .trim();
  }

  /// استخراج قائمة عمليات (واحدة أو أكثر) من رد النموذج بأمان تام.
  static List<ParsedTransaction> parseTransactionsFromResponse(String response) {
    final match = RegExp(r'```(?:json)?\s*([\s\S]*?)```').firstMatch(response);
    if (match == null) return const [];

    final jsonStr = match.group(1)?.trim() ?? '';
    if (jsonStr.isEmpty) return const [];

    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map) return const [];

      final results = <ParsedTransaction>[];
      if (decoded['transactions'] is List) {
        for (final item in decoded['transactions'] as List) {
          final parsed = ParsedTransaction.tryFromJson(
            item,
            fallbackId: _uuid.v4(),
          );
          if (parsed != null) results.add(parsed);
        }
      } else if (decoded['transaction'] is Map) {
        final parsed = ParsedTransaction.tryFromJson(
          decoded['transaction'],
          fallbackId: _uuid.v4(),
        );
        if (parsed != null) results.add(parsed);
      }
      return results;
    } catch (_) {
      return const [];
    }
  }
}
