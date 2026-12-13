import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../data/repositories/app_repository.dart';
import '../models/chat_message.dart';
import '../models/transaction_model.dart';
import '../services/local_ai/on_device_classifier.dart';
import '../services/local_ai/rasidy_local_ai_engine.dart';

export '../services/local_ai/rasidy_local_ai_engine.dart'
    show AiFinancialContext, LocalAiReply, RasidyLocalAiEngine;
export '../services/local_ai/on_device_classifier.dart'
    show ClassificationResult, FinancialIntent;

/// مزوّد المساعد المالي المحلي الذكي:
/// - يعمل 100% على الجهاز بدون إنترنت وبدون أي خوادم أو مفاتيح AI خارجية.
/// - حجم خفيف جداً (< 100 KB) ومبني خصيصاً لسياق «رصيدي».
/// - يتعلّم تلقائياً من عمليات المستخدم وتصنيفاته المخصصة مع حفظ الذاكرة محلياً.
class AiAssistantProvider extends ChangeNotifier {
  final AppRepository _repository;
  final RasidyLocalAiEngine _localEngine;
  static const _uuid = Uuid();

  String _userId = 'guest';
  bool _isLoading = false;
  List<ChatMessage> _messages = [];

  AiAssistantProvider(
    this._repository, {
    RasidyLocalAiEngine? localEngine,
  }) : _localEngine = localEngine ?? RasidyLocalAiEngine();

  bool get isLoading => _isLoading;
  int get learnedExamplesCount => _localEngine.learnedExamplesCount;
  int get localModelSizeKb => _localEngine.estimatedSizeKb;
  RasidyLocalAiEngine get localEngine => _localEngine;
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  void loadForUser(String userId) {
    _isLoading = false;
    _userId = userId;
    _messages = _repository.loadChatMessages(userId);
    if (_messages.isEmpty) {
      _messages = [_buildWelcomeMessage()];
    }

    // تحميل ذاكرة التعلّم الشخصي للمستخدم أو بناؤها تلقائياً من عملياته السابقة
    final savedMem = _repository.loadAiPersonalMemory(userId);
    if (savedMem.isNotEmpty) {
      _localEngine.importPersonalMemory(savedMem);
    } else {
      _localEngine.resetPersonalMemory();
      final historyTxs = _repository.loadTransactions(userId);
      for (final tx in historyTxs.take(150)) {
        _localEngine.learnFromTransaction(tx);
      }
      if (_localEngine.learnedExamplesCount > 0) {
        _repository.saveAiPersonalMemory(
          userId,
          _localEngine.exportPersonalMemory(),
        );
      }
    }

    notifyListeners();
  }

  void reset() {
    _isLoading = false;
    _userId = 'guest';
    _messages = [];
    _localEngine.resetPersonalMemory();
    notifyListeners();
  }

  /// تدريب المحرك المحلي فوراً عند حفظ أو تعديل أي عملية مالية.
  Future<void> learnFromTransaction(TransactionModel tx) async {
    _localEngine.learnFromTransaction(tx);
    await _repository.saveAiPersonalMemory(
      _userId,
      _localEngine.exportPersonalMemory(),
    );
    notifyListeners();
  }

  /// إعادة ضبط ذاكرة التعلّم الشخصي للمحرك المحلي فقط (دون مسح العمليات).
  Future<void> resetLocalLearning() async {
    _localEngine.resetPersonalMemory();
    await _repository.clearAiPersonalMemory(_userId);
    notifyListeners();
  }

  /// اقتراح تصنيف ذكي فوري أثناء كتابة عنوان العملية.
  ClassificationResult suggestCategory(
    String text, {
    required TransactionType type,
    required List<String> availableCategories,
  }) {
    return _localEngine.suggestCategory(
      text,
      type: type,
      availableCategories: availableCategories,
    );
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
          ? 'أهلاً بك في رصيدي! أنا **مساعدك المالي المحلي الذكي** — أعمل مباشرة على جهازك بدون إنترنت وبحجم خفيف جداً.\n'
              'أخبرني بما صرفته باللهجة العادية (مثلاً: «اتغديت بألف وخمسمية وركبت باص بميتين أمس») '
              'أو اسألني عن تحليلاتك وميزانيتك اليومية!'
          : 'Welcome to Rasidy! I am your **built-in Local Financial AI** — running 100% on-device offline.\n'
              'Tell me what you spent naturally (e.g. "Spent five hundred on lunch and 300 on bus yesterday") '
              'or ask me to analyze your spending and daily budget!',
      isUser: false,
    );
  }

  Future<void> sendMessage(
    String userText, {
    required AiFinancialContext financialContext,
  }) async {
    final trimmed = userText.trim();
    if (trimmed.isEmpty || _isLoading) return;

    final userMsg = ChatMessage(
      id: _uuid.v4(),
      text: trimmed,
      isUser: true,
    );

    _isLoading = true;
    final reply = _localEngine.respond(trimmed, context: financialContext);

    _messages = [
      ..._messages,
      userMsg,
      ChatMessage(
        id: _uuid.v4(),
        text: reply.text,
        isUser: false,
        parsedTransactions: reply.parsedTransactions,
      ),
    ];
    _isLoading = false;
    notifyListeners();
    await _repository.saveChatMessages(_userId, _messages);
  }

  Future<void> clearChat({bool isArabic = true}) async {
    _isLoading = false;
    _messages = [_buildWelcomeMessage(isArabic: isArabic)];
    notifyListeners();
    await _repository.saveChatMessages(_userId, _messages);
  }

  Future<void> markTransactionAsSaved({
    required String messageId,
    required String parsedTransactionId,
  }) async {
    final index = _messages.indexWhere((m) => m.id == messageId);
    if (index == -1) return;

    final updatedList = _messages[index].parsedTransactions.map((t) {
      if (t.id == parsedTransactionId) {
        return t.copyWith(isSaved: true);
      }
      return t;
    }).toList();

    final next = [..._messages];
    next[index] = next[index].copyWith(parsedTransactions: updatedList);
    _messages = next;
    notifyListeners();
    await _repository.saveChatMessages(_userId, _messages);
  }
}
