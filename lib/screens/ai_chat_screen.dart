import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../config/app_theme.dart';
import '../core/utils/currency_formatter.dart';
import '../models/chat_message.dart';
import '../models/transaction_model.dart';
import '../providers/ai_assistant_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/category_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/transaction_provider.dart';
import 'add_edit_transaction_screen.dart';

class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  static const _uuid = Uuid();

  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  AiAssistantProvider? _aiProvider;
  bool _scrollScheduled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _aiProvider = context.read<AiAssistantProvider>();
      _aiProvider!.ensureWelcomeMessage();
      _aiProvider!.addListener(_scheduleScrollToBottom);
    });
  }

  @override
  void dispose() {
    _aiProvider?.removeListener(_scheduleScrollToBottom);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scheduleScrollToBottom() {
    if (_scrollScheduled || !mounted) return;
    _scrollScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  AiFinancialContext _buildContext() {
    final tx = context.read<TransactionProvider>();
    final budget = context.read<BudgetProvider>();
    final cats = context.read<CategoryProvider>();
    final theme = context.read<ThemeProvider>();
    final month = tx.selectedMonth;

    return AiFinancialContext(
      currency: theme.currency,
      selectedMonth: month,
      monthlyIncome: tx.getMonthlyIncome(month),
      monthlyExpense: tx.getMonthlyExpense(month),
      totalBalance: tx.getBalance(),
      monthlyBudget: budget.monthlyBudget,
      spendingByCategory: tx.getExpenseByCategory(month),
      recentTransactions: tx.getTransactionsForMonth(month),
      expenseCategories: cats.categoryNamesForType(TransactionType.expense),
      incomeCategories: cats.categoryNamesForType(TransactionType.income),
    );
  }

  Future<void> _sendMessage(String text) async {
    final ai = context.read<AiAssistantProvider>();
    if (ai.isLoading || text.trim().isEmpty) return;
    _messageController.clear();
    await ai.sendMessage(text, financialContext: _buildContext());
  }

  Future<void> _saveParsedTransaction(
    String messageId,
    ParsedTransaction item,
  ) async {
    final tx = TransactionModel(
      id: _uuid.v4(),
      title: item.title,
      amount: item.amount,
      category: item.category,
      note: item.note,
      type: item.type,
      date: DateTime.now(),
    );

    final transProvider = context.read<TransactionProvider>();
    final aiProvider = context.read<AiAssistantProvider>();

    await transProvider.addTransaction(tx);
    await aiProvider.markTransactionAsSaved(
      messageId: messageId,
      parsedTransactionId: item.id,
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppTheme.incomeColor,
        content: Text('تم حفظ العملية بنجاح'),
      ),
    );
  }

  Future<void> _editAndSaveParsed(
    String messageId,
    ParsedTransaction item,
  ) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddEditTransactionScreen(
          initialType: item.type,
          prefilledTitle: item.title,
          prefilledAmount: item.amount,
          prefilledCategory: item.category,
          prefilledNote: item.note,
        ),
      ),
    );

    if (saved == true && mounted) {
      await context.read<AiAssistantProvider>().markTransactionAsSaved(
            messageId: messageId,
            parsedTransactionId: item.id,
          );
    }
  }

  Future<void> _confirmClearChat() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('مسح المحادثة'),
        content: const Text('هل تريد مسح سجل المحادثة والبدء من جديد؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppTheme.expenseColor),
            onPressed: () => Navigator.pop(dialogCtx, true),
            child: const Text('مسح'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<AiAssistantProvider>().clearChat();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = context.watch<ThemeProvider>().currency;
    final aiProvider = context.watch<AiAssistantProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, size: 22),
            SizedBox(width: 8),
            Text('المساعد المالي الذكي'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'مسح المحادثة',
            icon: const Icon(Icons.delete_outline),
            onPressed: _confirmClearChat,
          ),
        ],
      ),
      body: Column(
        children: [
          if (!aiProvider.isAiConfigured)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: AppTheme.warningColor.withValues(alpha: 0.14),
              child: const Row(
                children: [
                  Icon(Icons.offline_bolt, color: AppTheme.warningColor),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'الوضع المحلي مفعّل: يمكنك تسجيل العمليات نصياً بدون إنترنت، أو إضافة اتصال Gemini من الإعدادات للتحليل الذكي.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

          // -------- قائمة الرسائل --------
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: aiProvider.messages.length,
              itemBuilder: (context, index) {
                final message = aiProvider.messages[index];
                final isLast = index == aiProvider.messages.length - 1;
                final showTyping = !message.isUser &&
                    message.text.isEmpty &&
                    aiProvider.isLoading &&
                    isLast;

                return _MessageBubble(
                  message: message,
                  currency: currency,
                  showTyping: showTyping,
                  isLoading: aiProvider.isLoading,
                  onRetry: aiProvider.retryLastMessage,
                  onSaveTransaction: (tx) =>
                      _saveParsedTransaction(message.id, tx),
                  onEditTransaction: (tx) => _editAndSaveParsed(message.id, tx),
                );
              },
            ),
          ),

          // -------- اقتراحات عملية سريعة --------
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              children: [
                _quickChip('اتغديت ب 1500 وباص ب 300', aiProvider.isLoading),
                _quickChip('حلل مصروفاتي هذا الشهر', aiProvider.isLoading),
                _quickChip('وين أكثر شي تروح فلوسي؟', aiProvider.isLoading),
                _quickChip('كم أقدر أصرف يومياً؟', aiProvider.isLoading),
                _quickChip('أبوي أعطاني 20000', aiProvider.isLoading),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // -------- شريط الإدخال --------
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(
              color: theme.cardTheme.color,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 8,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    textInputAction: TextInputAction.send,
                    decoration: InputDecoration(
                      hintText: 'اكتب مصروفك أو سؤالك المالي...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.55),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                    ),
                    onSubmitted: aiProvider.isLoading ? null : _sendMessage,
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  backgroundColor: aiProvider.isLoading
                      ? theme.disabledColor
                      : AppTheme.primaryColor,
                  child: IconButton(
                    tooltip: 'إرسال',
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                    onPressed: aiProvider.isLoading
                        ? null
                        : () => _sendMessage(_messageController.text),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickChip(String label, bool disabled) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ActionChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        onPressed: disabled ? null : () => _sendMessage(label),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final AppCurrency currency;
  final bool showTyping;
  final bool isLoading;
  final VoidCallback onRetry;
  final ValueChanged<ParsedTransaction> onSaveTransaction;
  final ValueChanged<ParsedTransaction> onEditTransaction;

  const _MessageBubble({
    required this.message,
    required this.currency,
    required this.showTyping,
    required this.isLoading,
    required this.onRetry,
    required this.onSaveTransaction,
    required this.onEditTransaction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUser = message.isUser;

    return Align(
      alignment: isUser
          ? AlignmentDirectional.centerStart
          : AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.84,
        ),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser ? AppTheme.primaryColor : theme.cardTheme.color,
          borderRadius: BorderRadiusDirectional.only(
            topStart: const Radius.circular(16),
            topEnd: const Radius.circular(16),
            bottomStart: Radius.circular(isUser ? 4 : 16),
            bottomEnd: Radius.circular(isUser ? 16 : 4),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 5,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (message.isOfflineFallback)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.offline_bolt,
                      size: 14,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'تحليل محلي بدون إنترنت',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            if (showTyping)
              const _TypingIndicator()
            else if (message.hasFailed)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: AppTheme.expenseColor,
                        size: 18,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          message.text,
                          style: const TextStyle(
                            color: AppTheme.expenseColor,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: isLoading ? null : onRetry,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('إعادة المحاولة'),
                  ),
                ],
              )
            else
              _FormattedMessageText(
                text: message.text,
                color: isUser ? Colors.white : theme.colorScheme.onSurface,
              ),
            if (message.parsedTransactions.isNotEmpty) ...[
              const SizedBox(height: 12),
              ...message.parsedTransactions.map(
                (parsed) => _ParsedTransactionCard(
                  item: parsed,
                  currency: currency,
                  onSave: () => onSaveTransaction(parsed),
                  onEdit: () => onEditTransaction(parsed),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ParsedTransactionCard extends StatelessWidget {
  final ParsedTransaction item;
  final AppCurrency currency;
  final VoidCallback onSave;
  final VoidCallback onEdit;

  const _ParsedTransactionCard({
    required this.item,
    required this.currency,
    required this.onSave,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isIncome = item.type == TransactionType.income;
    final accent = isIncome ? AppTheme.incomeColor : AppTheme.expenseColor;

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isIncome ? Icons.arrow_downward : Icons.arrow_upward,
                size: 16,
                color: accent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.title,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                CurrencyFormatter.format(item.amount, currency),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'التصنيف: ${item.category} • ${isIncome ? "دخل" : "مصروف"}',
            style: TextStyle(
              fontSize: 12,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 10),
          if (item.isSaved)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: AppTheme.incomeColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle,
                    color: AppTheme.incomeColor,
                    size: 18,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'تم الحفظ',
                    style: TextStyle(
                      color: AppTheme.incomeColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onSave,
                    icon: const Icon(Icons.save_outlined, size: 17),
                    label: const Text('حفظ'),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onEdit,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  child: const Text('تعديل'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

/// عارض خفيف للنص يدعم تنسيق العريض **bold** دون إظهار النجمات الخام.
class _FormattedMessageText extends StatelessWidget {
  final String text;
  final Color color;

  const _FormattedMessageText({
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final spans = <TextSpan>[];
    final regex = RegExp(r'\*\*(.+?)\*\*');
    int lastEnd = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      spans.add(
        TextSpan(
          text: match.group(1),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      );
      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }

    return SelectableText.rich(
      TextSpan(
        style: TextStyle(color: color, fontSize: 14.5, height: 1.55),
        children: spans,
      ),
    );
  }
}

class _TypingIndicator extends StatelessWidget {
  const _TypingIndicator();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'جاري التفكير...',
          style: TextStyle(
            fontSize: 13,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
