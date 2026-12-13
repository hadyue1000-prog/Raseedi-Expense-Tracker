import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// نظام الترجمة ثنائي اللغة (العربية RTL / الإنجليزية LTR) بدون تعقيد codegen.
class AppLocalizations {
  final Locale locale;

  const AppLocalizations(this.locale);

  bool get isArabic => locale.languageCode == 'ar';

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        const AppLocalizations(Locale('ar'));
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  String _t(String ar, String en) => isArabic ? ar : en;

  // ==================== عام ====================
  String get appName => _t('رصيدي', 'Rasidy');
  String get appTagline => _t(
        'إدارة مصروفاتك وميزانيتك بذكاء',
        'Manage your expenses & budget smartly',
      );
  String get save => _t('حفظ', 'Save');
  String get cancel => _t('إلغاء', 'Cancel');
  String get close => _t('إغلاق', 'Close');
  String get edit => _t('تعديل', 'Edit');
  String get delete => _t('حذف', 'Delete');
  String get add => _t('إضافة', 'Add');
  String get undo => _t('تراجع', 'Undo');
  String get retry => _t('إعادة المحاولة', 'Retry');
  String get all => _t('الكل', 'All');
  String get monthly => _t('شهري', 'Monthly');
  String get optional => _t('اختياري', 'Optional');
  String get clear => _t('مسح', 'Clear');
  String get language => _t('اللغة', 'Language');
  String get arabic => _t('العربية', 'Arabic');
  String get english => _t('الإنجليزية', 'English');

  // ==================== شريط التنقل ====================
  String get navHome => _t('الرئيسية', 'Home');
  String get navTransactions => _t('العمليات', 'Transactions');
  String get navStatistics => _t('الإحصائيات', 'Statistics');
  String get navAssistant => _t('المساعد', 'Assistant');
  String get navSettings => _t('الإعدادات', 'Settings');

  // ==================== الترحيب والمصادقة ====================
  String get welcomeTitle => _t('مرحباً بك في رصيدي', 'Welcome to Rasidy');
  String get welcomeDesc => _t(
        'تابع مصروفاتك ودخلك وميزانيتك الشهرية بسهولة محلياً وسحابياً، مع مساعد مالي ذكي يحفظ عملياتك من رسائلك اليومية.',
        'Track your income, expenses, and monthly budget locally & in the cloud, with an AI assistant that logs transactions from chat.',
      );
  String get feature1 => _t(
        'سجّل دخلك ومصروفاتك بضغطة زر أو عبر الدردشة',
        'Log income & expenses in one tap or via AI chat',
      );
  String get feature2 => _t(
        'رسوم بيانية واضحة لتوزيع إنفاقك الشهري',
        'Clear charts showing your monthly spending breakdown',
      );
  String get feature3 => _t(
        'حفظ محلي دائم ومزامنة سحابية آمنة لحسابك',
        'Offline-first local storage with secure cloud sync',
      );
  String get startDirectly => _t('ابدأ الآن مباشرة', 'Start Now (Guest)');
  String get loginOrRegister =>
      _t('تسجيل الدخول أو إنشاء حساب', 'Sign In or Create Account');

  String get login => _t('تسجيل الدخول', 'Sign In');
  String get loginSubtitle =>
      _t('أدخل بيانات حسابك للمتابعة', 'Enter your credentials to continue');
  String get email => _t('البريد الإلكتروني', 'Email');
  String get password => _t('كلمة المرور', 'Password');
  String get confirmPassword => _t('تأكيد كلمة المرور', 'Confirm Password');
  String get fullName => _t('الاسم الكامل', 'Full Name');
  String get role => _t('الصفة', 'Role');
  String get continueAsGuest =>
      _t('المتابعة بدون حساب (محلياً)', 'Continue Without Account (Local)');
  String get noAccount => _t('ليس لديك حساب؟', "Don't have an account?");
  String get createNewAccount => _t('أنشئ حساباً جديداً', 'Create Account');
  String get createAccountTitle => _t('إنشاء حساب جديد', 'Create New Account');
  String get createAccountHeader =>
      _t('أنشئ حسابك الشخصي', 'Create Your Account');
  String get createAccountCloudHint => _t(
        'حساب سحابي عبر Supabase مع حفظ محلي فوري ومزامنة بين أجهزتك.',
        'Cloud account via Supabase with instant local storage & multi-device sync.',
      );
  String get createAccountLocalHint => _t(
        'تُحفظ بياناتك محلياً ومعزولة عن أي حساب آخر، ويمكنك ربط السحابة من الإعدادات لاحقاً.',
        'Data is stored locally & isolated on this device. You can connect cloud sync later in Settings.',
      );
  String get createAccountAndContinue =>
      _t('إنشاء الحساب والمتابعة', 'Create Account & Continue');
  String get alreadyHaveAccount =>
      _t('لديك حساب بالفعل؟', 'Already have an account?');
  String get accountCreatedSuccess => _t(
        'تم إنشاء حسابك وتسجيل دخولك بنجاح',
        'Account created and signed in successfully',
      );
  String get showPassword => _t('إظهار كلمة المرور', 'Show password');
  String get hidePassword => _t('إخفاء كلمة المرور', 'Hide password');
  String get cloudAuthActive =>
      _t('تسجيل الدخول السحابي مفعّل (Supabase)', 'Cloud Auth Active (Supabase)');
  String get localAuthMode =>
      _t('وضع الحساب المحلي (اربط Supabase من الإعدادات للمزامنة)', 'Local Account Mode (Connect Supabase in Settings to sync)');

  // ==================== الرئيسية ====================
  String greeting(String name) => _t('مرحباً، $name', 'Hello, $name');
  String get totalBalance =>
      _t('الرصيد الإجمالي الحالي', 'Current Total Balance');
  String get monthIncome => _t('دخل الشهر', 'Monthly Income');
  String get monthExpense => _t('مصروفات الشهر', 'Monthly Expenses');
  String get monthlyBudget => _t('الميزانية الشهرية', 'Monthly Budget');
  String get notSet => _t('غير محددة', 'Not set');
  String consumedPercent(String pct) =>
      _t('استُهلك $pct%', '$pct% used');
  String remainingLabel(String amount) =>
      _t('المتبقي: $amount', 'Remaining: $amount');
  String get tapToSetBudget => _t(
        'اضغط هنا لضبط ميزانيتك الشهرية ومتابعة استهلاكك',
        'Tap here to set your monthly budget & track spending',
      );
  String get quickActions => _t('إجراءات سريعة', 'Quick Actions');
  String get expense => _t('مصروف', 'Expense');
  String get income => _t('دخل', 'Income');
  String get expenses => _t('مصروفات', 'Expenses');
  String get budget => _t('الميزانية', 'Budget');
  String get categories => _t('التصنيفات', 'Categories');
  String get recentTransactions => _t('آخر العمليات', 'Recent Transactions');
  String get viewAll => _t('عرض الكل', 'View All');
  String get noTransactionsMonth =>
      _t('لا توجد عمليات في هذا الشهر بعد', 'No transactions this month yet');
  String get noTransactionsMonthSub => _t(
        'أضف أول دخل أو مصروف، أو أخبر المساعد الذكي بما صرفته.',
        'Add your first income or expense, or tell the AI assistant.',
      );
  String get addExpense => _t('إضافة مصروف', 'Add Expense');
  String get addIncome => _t('إضافة دخل', 'Add Income');
  String get editTransaction => _t('تعديل العملية', 'Edit Transaction');
  String get newTransaction => _t('عملية جديدة', 'New Transaction');

  // ==================== إضافة / تعديل عملية ====================
  String amountLabel(String currencyName) =>
      _t('المبلغ ($currencyName)', 'Amount ($currencyName)');
  String get transactionTitleOptional =>
      _t('عنوان العملية (اختياري)', 'Title (Optional)');
  String get incomeTitleHint =>
      _t('مثال: مصروف شهر ديسمبر', 'e.g. Monthly Allowance');
  String get expenseTitleHint =>
      _t('مثال: غداء مع الزملاء', 'e.g. Lunch with friends');
  String get incomeSource => _t('مصدر الدخل', 'Income Source');
  String get category => _t('التصنيف', 'Category');
  String get dateAndTime => _t('التاريخ والوقت', 'Date & Time');
  String get noteOptional => _t('ملاحظة (اختياري)', 'Note (Optional)');
  String get noteHint => _t('أي تفاصيل إضافية...', 'Any additional notes...');
  String get note => _t('ملاحظة', 'Note');
  String get saveChanges => _t('حفظ التعديلات', 'Save Changes');
  String get saveIncome => _t('حفظ الدخل', 'Save Income');
  String get saveExpense => _t('حفظ المصروف', 'Save Expense');
  String get transactionUpdated =>
      _t('تم تحديث العملية بنجاح', 'Transaction updated successfully');
  String get incomeSaved =>
      _t('تم حفظ الدخل بنجاح', 'Income saved successfully');
  String get expenseSaved =>
      _t('تم حفظ المصروف بنجاح', 'Expense saved successfully');
  String get deleteTransaction => _t('حذف العملية', 'Delete Transaction');
  String confirmDeleteTx(String title) => _t(
        'هل أنت متأكد من حذف «$title»؟',
        'Are you sure you want to delete "$title"?',
      );
  String deletedTx(String title) =>
      _t('تم حذف «$title»', 'Deleted "$title"');

  // ==================== العمليات ====================
  String get transactionsTitle => _t('العمليات المالية', 'Transactions');
  String get searchHint => _t(
        'ابحث بالعنوان أو التصنيف أو الملاحظة...',
        'Search by title, category, or note...',
      );
  String get allCategories => _t('كل التصنيفات', 'All Categories');
  String get noMatchingFilter => _t(
        'لا توجد عمليات تطابق الفلتر الحالي',
        'No transactions match your filters',
      );
  String get noTransactionsYet =>
      _t('لا توجد عمليات مسجلة', 'No transactions yet');
  String get tryChangingFilter => _t(
        'جرّب تغيير كلمة البحث أو مسح الفلاتر.',
        'Try changing your search query or clearing filters.',
      );
  String get tapNewTxHint => _t(
        'اضغط على «عملية جديدة» للبدء في تسجيل مصروفاتك.',
        'Tap "New Transaction" to start tracking your finances.',
      );
  String get clearFilters => _t('مسح الفلاتر', 'Clear Filters');
  String get prevMonth => _t('الشهر السابق', 'Previous Month');
  String get nextMonth => _t('الشهر التالي', 'Next Month');
  String get tapForCurrentMonth =>
      _t('اضغط للعودة للشهر الحالي', 'Tap to return to current month');

  // ==================== الإحصائيات ====================
  String get statisticsTitle =>
      _t('الإحصائيات والتقارير', 'Statistics & Reports');
  String get monthNet => _t('صافي الشهر', 'Monthly Net');
  String get dailyAvgExpense => _t('معدل الصرف اليومي', 'Daily Avg Expense');
  String get biggestExpense => _t('أكبر مصروف', 'Biggest Expense');
  String get none => _t('لا يوجد', 'None');
  String get incomeCountLabel => _t('عمليات الدخل', 'Income');
  String get expenseCountLabel => _t('عمليات المصروف', 'Expenses');
  String get totalLabel => _t('الإجمالي', 'Total');
  String get spendingByCategory =>
      _t('توزيع المصروفات حسب التصنيف', 'Spending by Category');
  String get noExpensesMonth =>
      _t('لا توجد مصروفات في هذا الشهر', 'No expenses this month');
  String get noExpensesMonthSub => _t(
        'ستظهر النسب والتصنيفات تلقائياً عند إضافة مصروفات.',
        'Category percentages will appear automatically once you add expenses.',
      );
  String get totalSpending => _t('إجمالي الصرف', 'Total Spent');
  String get sixMonthComparison => _t(
        'مقارنة الدخل والمصروفات (آخر 6 أشهر)',
        'Income vs Expenses (Last 6 Months)',
      );
  String monthSummaryLine(String inc, String exp) => _t(
        'دخل الشهر: $inc  •  مصروفه: $exp',
        'Income: $inc  •  Expenses: $exp',
      );

  // ==================== الميزانية ====================
  String get setMonthlyBudgetLabel =>
      _t('الميزانية الشهرية المحددة', 'Configured Monthly Budget');
  String get notSetYet => _t('لم تُحدد بعد', 'Not set yet');
  String get noBudgetBannerTitle =>
      _t('لم تقم بتحديد ميزانية شهرية بعد', 'No monthly budget set yet');
  String get noBudgetBannerSub => _t(
        'أدخل مبلغ ميزانيتك بالأسفل لمتابعة نسبة استهلاكك وتنبيهاتك.',
        'Enter your monthly limit below to monitor usage and alerts.',
      );
  String budgetExceededAlert(String extraPct) => _t(
        'تجاوزت ميزانيتك هذا الشهر بنسبة $extraPct%!',
        'You exceeded your monthly budget by $extraPct%!',
      );
  String budgetNearAlert(String pct) => _t(
        'تنبيه: استهلكت $pct% من ميزانيتك الشهرية.',
        'Warning: You have used $pct% of your monthly budget.',
      );
  String get usageRatioLabel => _t('نسبة الاستهلاك', 'Budget Usage');
  String get spentThisMonth => _t('المُنفَق هذا الشهر', 'Spent This Month');
  String get remaining => _t('المتبقي', 'Remaining');
  String get exceeded => _t('التجاوز', 'Exceeded');
  String get updateOverallBudget =>
      _t('تحديث الميزانية الكلية', 'Update Overall Budget');
  String get saveBudget => _t('حفظ الميزانية', 'Save Budget');
  String get budgetUpdatedSuccess =>
      _t('تم تحديث الميزانية الشهرية بنجاح', 'Monthly budget updated');
  String get categoryBudgetsTitle =>
      _t('ميزانية لكل تصنيف (اختياري)', 'Per-Category Budgets (Optional)');
  String get categoryBudgetsSub => _t(
        'اضبط حداً شهرياً خاصاً لكل فئة للتحكم الدقيق في الصرف.',
        'Set a monthly cap per category for finer spending control.',
      );
  String spentOfLimit(String spent, String limit) => _t(
        'صُرف $spent من $limit',
        'Spent $spent of $limit',
      );
  String spentNoLimit(String spent) => _t(
        'صُرف $spent (بدون حد)',
        'Spent $spent (no limit)',
      );
  String get setLimit => _t('ضبط حد', 'Set Limit');
  String categoryLimitTitle(String cat) =>
      _t('حد تصنيف «$cat»', 'Limit for "$cat"');
  String get monthlyLimitZeroClear => _t(
        'الحد الشهري (أدخل 0 لإلغاء الحد)',
        'Monthly limit (enter 0 to remove)',
      );

  // ==================== التصنيفات ====================
  String get manageCategories => _t('إدارة التصنيفات', 'Manage Categories');
  String get newCategory => _t('تصنيف جديد', 'New Category');
  String get customBadge => _t('مخصص', 'Custom');
  String get deleteCategoryTitle => _t('حذف التصنيف', 'Delete Category');
  String deleteCategoryBody(String name) => _t(
        'هل أنت متأكد من حذف تصنيف «$name»؟\nسيتم نقل أي عمليات مرتبطة به إلى تصنيف «أخرى».',
        'Delete category "$name"?\nAny linked transactions will be moved to "Other".',
      );
  String deletedCategoryMsg(String name) =>
      _t('تم حذف تصنيف «$name»', 'Deleted category "$name"');
  String get addCategoryTitle => _t('إضافة تصنيف جديد', 'Add New Category');
  String get editCategoryTitle => _t('تعديل التصنيف', 'Edit Category');
  String get categoryName => _t('اسم التصنيف', 'Category Name');
  String get categoryNameHint => _t('مثال: رياضة، هدايا', 'e.g. Gym, Gifts');
  String get descriptionOptional =>
      _t('الوصف (اختياري)', 'Description (Optional)');
  String get descriptionHint =>
      _t('مثال: اشتراك النادي الرياضي', 'e.g. Monthly gym membership');
  String get chooseColor => _t('اختر اللون', 'Choose Color');
  String get chooseIcon => _t('اختر الأيقونة', 'Choose Icon');

  // ==================== المساعد الذكي ====================
  String get aiAssistantTitle =>
      _t('المساعد المالي الذكي', 'AI Financial Assistant');
  String get clearChatTitle => _t('مسح المحادثة', 'Clear Chat');
  String get clearChatBody => _t(
        'هل تريد مسح سجل المحادثة والبدء من جديد؟',
        'Do you want to clear the chat history and start fresh?',
      );
  String aiLocalStatusBar(int sizeKb, int learnedCount) => _t(
        'محرك رصيدي المحلي • بدون إنترنت (~$sizeKb ك.ب${learnedCount > 0 ? ' • تعلّم من $learnedCount عملية' : ''})',
        'Rasidy Local AI • Offline (~$sizeKb KB${learnedCount > 0 ? ' • Learned $learnedCount items' : ''})',
      );
  String get aiInputHint => _t(
        'اكتب مصروفك أو سؤالك المالي...',
        'Type an expense or ask a financial question...',
      );
  String get send => _t('إرسال', 'Send');
  String smartSuggestionLabel(String categoryName) =>
      _t('اقتراح ذكي: $categoryName', 'Smart pick: $categoryName');
  String get savedTag => _t('تم الحفظ', 'Saved');
  String get savedSuccess => _t('تم حفظ العملية بنجاح', 'Transaction saved');
  List<String> get aiQuickChips => isArabic
      ? const [
          'اتغديت بألف وخمسمية وباص بميتين',
          'حلل مصروفاتي هذا الشهر',
          'وين أكثر شي تروح فلوسي؟',
          'كم أقدر أصرف يومياً؟',
          'كيف أوفر فلوسي؟',
          'أبوي أعطاني عشرين ألف',
        ]
      : const [
          'Spent five hundred on lunch and 300 on bus',
          'Analyze my spending this month',
          'Where does most of my money go?',
          'How much can I spend per day?',
          'Tips to save money',
          'Received 20000 allowance',
        ];

  // ==================== الإعدادات والملف الشخصي والسحابة ====================
  String get settingsTitle => _t('الإعدادات', 'Settings');
  String get sectionAccount => _t('الحساب والمزامنة', 'Account & Sync');
  String get sectionFinance => _t('الإدارة المالية', 'Finance Management');
  String get sectionPreferences =>
      _t('المظهر واللغة والعملة', 'Appearance, Language & Currency');
  String get sectionAiAndData =>
      _t('الذكاء الاصطناعي والبيانات', 'AI & Data');
  String get sectionSystem => _t('النظام', 'System');

  String get profileTitle => _t('الملف الشخصي', 'Profile');
  String get editProfile => _t('تعديل الملف الشخصي', 'Edit Profile');
  String get guestModeSub => _t('وضع محلي بدون حساب', 'Local Guest Mode');
  String get cloudModeSub => _t('حساب سحابي متزامن', 'Cloud Synced Account');
  String get localAccountSub => _t('حساب محلي', 'Local Account');

  String get cloudSyncTitle =>
      _t('المزامنة السحابية (Supabase)', 'Cloud Sync (Supabase)');
  String get syncNow => _t('مزامنة الآن', 'Sync Now');
  String get syncing => _t('جاري المزامنة...', 'Syncing...');
  String get syncedSuccessfully =>
      _t('تمت المزامنة مع السحابة بنجاح', 'Synced with cloud successfully');
  String get cloudConnected => _t('متصل بـ Supabase', 'Connected to Supabase');
  String get cloudNotConfigured =>
      _t('غير مضبوط — يعمل محلياً فقط', 'Not configured — Local only');
  String get cloudSettingsTitle =>
      _t('إعدادات السحابة (Supabase)', 'Cloud Settings (Supabase)');
  String get cloudSettingsDesc => _t(
        'أدخل رابط المشروع (Project URL) ومفتاح (Anon Key) من لوحة تحكم Supabase لتفعيل تسجيل الدخول والمزامنة السحابية.',
        'Enter your Supabase Project URL and Anon Key to enable cloud authentication and two-way sync.',
      );
  String get supabaseUrlLabel => _t('رابط Supabase URL', 'Supabase Project URL');
  String get supabaseKeyLabel => _t('مفتاح Anon Key', 'Supabase Anon Key');
  String get cloudSettingsSaved => _t(
        'تم حفظ إعدادات السحابة بنجاح',
        'Cloud settings saved successfully',
      );
  String get cloudSignInRequiredToSync => _t(
        'سجّل الدخول بحساب سحابي أولاً لتفعيل المزامنة بين أجهزتك.',
        'Sign in with a cloud account first to sync across devices.',
      );

  String get budgetSub => _t(
        'ضبط الميزانية الكلية وميزانيات التصنيفات',
        'Manage overall & per-category budgets',
      );
  String get categoriesSub => _t(
        'إدارة تصنيفات المصروفات والدخل',
        'Manage expense & income categories',
      );
  String get themeTitle => _t('مظهر التطبيق', 'App Theme');
  String get themeSystem => _t('تلقائي حسب النظام', 'System Default');
  String get themeLight => _t('الوضع الفاتح', 'Light Mode');
  String get themeDark => _t('الوضع الداكن', 'Dark Mode');
  String get currencyTitle => _t('العملة الافتراضية', 'Default Currency');

  String get aiSettingsTitle =>
      _t('محرك الذكاء الاصطناعي المحلي', 'On-Device Local AI Engine');
  String get aiResetMemoryBtn =>
      _t('إعادة ضبط ذاكرة التعلّم الشخصي', 'Reset Personal AI Learning');
  String get aiResetMemoryDone =>
      _t('تم مسح ذاكرة التعلّم الشخصي للمحرك المحلي', 'Local AI personal learning reset');
  String get aiDialogDesc => _t(
        'محرك رصيدي المحلي مُدمج بالكامل داخل التطبيق (< 100 كيلوبايت) ويعمل على جهازك بنسبة 100% بدون إنترنت وبدون أي خوادم خارجية:',
        'Rasidy Local AI is built directly into the app (< 100 KB) and runs 100% on-device offline with zero external servers:',
      );
  List<String> get aiLocalCapabilities => isArabic
      ? const [
          'فهم الأرقام الكلامية واللهجات (ألف وخمسمية، نص ألف، ميتين، 1.5k)',
          'التعرف على التواريخ النسبية (أمس، أول أمس، قبل 3 أيام)',
          'تعلّم ذاتي مستمر من عملياتك وتصنيفاتك المخصصة',
          'تحليل الشهر، الحد اليومي الآمن، التوقعات، ونصائح توفير مخصصة',
        ]
      : const [
          'Understands spoken Arabic & English numbers (five hundred, 1.5k)',
          'Extracts relative dates (yesterday, 3 days ago)',
          'Continuously learns from your transactions & custom categories',
          'Monthly analysis, safe daily limit, forecasts & saving tips',
        ];

  String get backupTitle =>
      _t('نسخ احتياطي واستعادة (JSON)', 'Backup & Restore (JSON)');
  String get backupSub => _t(
        'تصدير أو استيراد بياناتك محلياً',
        'Export or import your local data',
      );
  String get copyBackupTitle =>
      _t('نسخ نسخة احتياطية (JSON)', 'Copy JSON Backup');
  String get copyBackupSub => _t(
        'تُنسخ بياناتك إلى الحافظة لحفظها بأمان',
        'Copies your data to clipboard for safekeeping',
      );
  String get backupCopied => _t(
        'تم نسخ النسخة الاحتياطية إلى الحافظة',
        'Backup copied to clipboard',
      );
  String get restoreBackupTitle =>
      _t('استعادة من الحافظة (JSON)', 'Restore from Clipboard (JSON)');
  String get restoreBackupSub => _t(
        'استيراد نسخة احتياطية محفوظة مسبقاً',
        'Import a previously exported JSON backup',
      );
  String get clipboardEmpty => _t('الحافظة فارغة', 'Clipboard is empty');
  String get backupRestored => _t(
        'تم استعادة النسخة الاحتياطية بنجاح',
        'Backup restored successfully',
      );
  String get backupInvalid =>
      _t('ملف النسخة الاحتياطية غير صالح', 'Invalid backup JSON format');

  String get logout => _t('تسجيل الخروج', 'Sign Out');
  String get logoutSub => _t(
        'الخروج من الجلسة الحالية مع حفظ بياناتك',
        'Sign out of current session while keeping data safe',
      );
  String get logoutConfirm => _t(
        'هل أنت متأكد من تسجيل الخروج من الجلسة الحالية؟',
        'Are you sure you want to sign out?',
      );
  String get versionLabel => _t('الإصدار 2.1.0', 'Version 2.1.0');

  String get activitySummary =>
      _t('ملخص النشاط الإجمالي', 'Overall Activity Summary');
  String get accountInfo => _t('بيانات الحساب', 'Account Details');
  String get transactionsLabel => _t('العمليات', 'Transactions');
  String get balanceLabel => _t('الرصيد', 'Balance');
  String get nameLabel => _t('الاسم', 'Name');

  // ==================== ترجمة التصنيفات والأدوار الافتراضية ====================
  String localizeCategoryName(String storedName) {
    if (isArabic) return storedName;
    const map = {
      'أكل': 'Food',
      'مواصلات': 'Transport',
      'دراسة': 'Education',
      'إنترنت': 'Internet',
      'سكن': 'Housing',
      'أخرى': 'Other',
      'مصروف والدين': 'Allowance',
      'عمل جزئي': 'Part-time Job',
      'منحة دراسية': 'Scholarship',
      'جائزة': 'Reward / Gift',
    };
    return map[storedName] ?? storedName;
  }

  String localizeCategoryDescription(String storedDesc) {
    if (isArabic) return storedDesc;
    const map = {
      'وجبات، مطاعم، مقاهي': 'Meals, restaurants & cafes',
      'باص، تاكسي، وقود': 'Bus, taxi & fuel',
      'كتب، ملازم، رسوم جامعية': 'Books, supplies & tuition',
      'باقات إنترنت واشتراكات': 'Data plans & subscriptions',
      'إيجار، فواتير، صيانة': 'Rent, bills & maintenance',
      'مصروفات متنوعة أخرى': 'Other miscellaneous expenses',
      'مصروف شهري من الأهل': 'Monthly family allowance',
      'راتب، مشاريع حرة، عمل جزئي': 'Salary, freelance & part-time',
      'منح أو مكافآت جامعية': 'University grants & stipends',
      'جوائز وهدايا نقدية': 'Prizes & cash gifts',
      'مصادر دخل أخرى': 'Other income sources',
      'تصنيف مخصص': 'Custom category',
    };
    return map[storedDesc] ?? storedDesc;
  }

  static const List<String> roleKeys = [
    'طالب جامعي',
    'موظف',
    'عمل حر',
    'أخرى',
  ];

  String localizeRole(String storedRole) {
    if (isArabic) return storedRole;
    const map = {
      'طالب جامعي': 'University Student',
      'موظف': 'Employee',
      'عمل حر': 'Freelancer',
      'أخرى': 'Other',
    };
    return map[storedRole] ?? storedRole;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'ar' || locale.languageCode == 'en';

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture<AppLocalizations>(AppLocalizations(locale));

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) =>
      false;
}

extension BuildContextL10n on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
