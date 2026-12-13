<div align="center">
  <img src="icon/logo.png" alt="شعار تطبيق رصيدي" width="120" />
  <h1>رصيدي — Rasidy</h1>
  <p><strong>تطبيق Flutter ثنائي اللغة (العربية RTL / الإنجليزية LTR) لإدارة المصروفات والدخل والميزانية الشهرية محلياً وسحابياً (Supabase) مع محرك ذكاء اصطناعي محلي مدمج بدون إنترنت</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-3.10+-0175C2?logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/Cloud-Supabase%20Auth%20%26%20Sync-3ECF8E?logo=supabase&logoColor=white" alt="Supabase" />
    <img src="https://img.shields.io/badge/Lang-AR%20%7C%20EN-2F8F83" alt="Arabic and English" />
    <img src="https://img.shields.io/badge/Local%20AI-On--Device%20%3C100KB-00897B" alt="Rasidy On-Device Local AI" />
  </p>
</div>

---

## نظرة عامة على المشروع

**رصيدي (Rasidy)** هو تطبيق متكامل لإدارة الأموال الشخصية يعمل بنهج **Offline-First + Cloud Sync** (تخزين محلي فوري مع مزامنة سحابية ثنائية الاتجاه عبر **Supabase**)، ويدعم اللغتين **العربية (RTL)** و**الإنجليزية (LTR)** بتبديل فوري، ويضم **محرك ذكاء اصطناعي محلي مدمج ومبني خصيصاً لسياق التطبيق (< 100 KB)** يعمل بنسبة **100% بدون إنترنت وبدون أي مفاتيح أو خوادم AI خارجية**: يحوّل الرسائل اليومية والأرقام الكلامية (مثل: *«اتغديت بألف وخمسمية وركبت باص بميتين أمس»* أو *"Spent five hundred on lunch and 300 on bus yesterday"*) إلى عمليات مصنّفة جاهزة للحفظ، يتعلّم ذاتياً من عملياتك، ويحلّل ميزانيتك ويحسب لك الحد اليومي الآمن.

---

## لقطات من التطبيق (Screenshots)

<div align="center">

### الواجهة الرئيسية واللغتان (العربية RTL والإنجليزية LTR)

| الترحيب (Onboarding) | تسجيل الدخول السحابي (Login) | الرئيسية — العربية (RTL) | الرئيسية — الإنجليزية (LTR) |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/onboarding.png" alt="شاشة الترحيب" width="205" /> | <img src="docs/screenshots/login.png" alt="تسجيل الدخول السحابي" width="205" /> | <img src="docs/screenshots/home.png" alt="الرئيسية بالعربية" width="205" /> | <img src="docs/screenshots/home_en.png" alt="Home in English" width="205" /> |

### إدارة العمليات والميزانية والإحصائيات والمساعد الذكي

| العمليات المالية (Transactions) | الإحصائيات (Statistics) | الميزانية الشهرية (Budget) | المساعد الذكي (Local AI) |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/transactions.png" alt="العمليات المالية" width="205" /> | <img src="docs/screenshots/statistics.png" alt="الإحصائيات" width="205" /> | <img src="docs/screenshots/budget.png" alt="الميزانية الشهرية" width="205" /> | <img src="docs/screenshots/ai_assistant.png" alt="المساعد الذكي" width="205" /> |

### التصنيفات والإعدادات والملف الشخصي

| إدارة التصنيفات (Categories) | الإعدادات والمزامنة (Settings) | الملف الشخصي (Profile) |
| :---: | :---: | :---: |
| <img src="docs/screenshots/categories.png" alt="التصنيفات" width="220" /> | <img src="docs/screenshots/settings.png" alt="الإعدادات" width="220" /> | <img src="docs/screenshots/profile.png" alt="الملف الشخصي" width="220" /> |

</div>

---

## المميزات الرئيسية

- **محرك ذكاء اصطناعي محلي مدمج (< 100 KB • 100% بدون إنترنت):**
  - معالج لغوي مالي (عربي فصيح وعامي + إنجليزي) يفهم **الأرقام الكلامية** (*ألف وخمسمية، نص ألف، ميتين، 1.5k، five hundred*) و**التواريخ النسبية** (*أمس، أول أمس، قبل 3 أيام، yesterday*).
  - مصنّف تعلّم آلي خفيف على الجهاز (**Multinomial Naive Bayes + Char 3-grams**) يتعلّم تلقائياً من عملياتك وتصنيفاتك المخصصة ويقترح التصنيف المناسب فورياً أثناء كتابة العملية.
  - محرك تحليلات وتوقعات مالية حقيقية بدون هلوسة: ملخص الشهر، الحد اليومي الآمن للصرف، توزيع المصروفات، تفاصيل أي تصنيف، أكبر المصروفات، ونصائح توفير مخصّصة لأرقامك.
- **تخزين محلي فوري + مزامنة سحابية (Supabase):**
  - مصادقة سحابية حقيقية (`Supabase Auth`) لإنشاء الحسابات وتسجيل الدخول عبر الأجهزة، مع وضع محلي دائم ووضع ضيف سريع بدون حساب.
  - حفظ محلي فوري لكل عملية وتصنيف وميزانية (يعمل 100% بدون إنترنت)، مع مزامنة ثنائية الاتجاه (`Two-Way Sync`) مع قاعدة بيانات PostgreSQL محمية بـ **Row Level Security (RLS)**.
- **ثنائي اللغة بالكامل (العربية RTL / الإنجليزية LTR):**
  - تبديل فوري بين العربية والإنجليزية من شاشة الترحيب أو تسجيل الدخول أو الإعدادات، مع تعريب التواريخ والأشهر والعملات والتصنيفات والتحقق والردود الذكية.
- **إدارة عمليات شاملة:** إضافة وتعديل وحذف (مع السحب للحذف وزر **تراجع Undo**)، اقتراح ذكي فوري للتصنيف، اختيار التاريخ والوقت، دعم الأرقام العربية (`١٥٠٠`) والكسور العشرية، بحث شامل، فلاتر بالشهر والنوع والتصنيف، وتجميع يومي (`اليوم` / `أمس`).
- **ميزانية شهرية وتصنيفات مرنة:** ميزانية كلية + حدود فرعية لكل تصنيف مرتبطة بمصروفات الشهر المحدد، وتنبيهات عند 80% وعند التجاوز، وإدارة كاملة لتصنيفات **المصروفات والدخل**.
- **إحصائيات ورسوم بيانية تفاعلية:** رسم دائري (Donut Chart) لتوزيع المصروفات حسب التصنيف، ورسم أعمدة لمقارنة الدخل والمصروفات عبر آخر 6 أشهر، ومعدل الصرف اليومي.
- **تخصيص ونسخ احتياطي:** الوضع الفاتح والداكن وتلقائي النظام، تعدد العملات (`ر.ي`، `ر.س`، `د.إ`، `ج.م`، `$`) بفواصل الآلاف، وتصدير/استيراد نسخة احتياطية بصيغة `JSON`.

---

## المتطلبات المسبقة (Prerequisites)

- **Flutter SDK** الإصدار `3.38+` (تم التحقق على Flutter `3.47.5` وDart `3.13.4`).
- **Android Studio / Visual Studio** (لبناء Android أو Windows) أو **Chrome** (للتشغيل على Web).
- *(اختياري لتخصيص مشروع سحابي خاص بك)* مشروع مجاني على [Supabase](https://supabase.com/).

---

## طريقة التثبيت وتشغيل المشروع

### 1. استنساخ المستودع وتثبيت الحزم

```bash
git clone https://github.com/hadyue1000-prog/Raseedi-Expense-Tracker.git
cd Raseedi-Expense-Tracker
flutter pub get
```

### 2. تشغيل التطبيق مباشرة

يعمل التطبيق مباشرة بمحرك الذكاء الاصطناعي المحلي المدمج (بدون أي مفاتيح API) وباتصال Supabase المُجهّز:

```bash
flutter run
# أو تحديد المنصة:
flutter run -d windows
flutter run -d chrome
flutter run -d android
```

### 3. تخصيص مشروع Supabase خاص بك (اختياري)

1. أنشئ مشروعاً جديداً في [Supabase Dashboard](https://supabase.com/dashboard).
2. افتح **SQL Editor**، انسخ محتوى الملف [`docs/supabase_schema.sql`](docs/supabase_schema.sql) واضغط **Run** لإنشاء الجداول (`profiles`, `transactions`, `categories`, `budgets`) وتفعيل سياسات الحماية **Row Level Security (RLS)** وTrigger إنشاء الملف الشخصي.
3. شغّل التطبيق بمشروعك عبر `--dart-define` (أو أدخل الرابط والمفتاح مباشرة من **الإعدادات ← المزامنة السحابية**):

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
  --dart-define=SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY
```

---

## الفحص والاختبارات (Analysis & Testing)

يحتوي المشروع على مجموعة اختبارات آلية شاملة تغطي المحرك المحلي الذكي (الأرقام الكلامية، التواريخ النسبية، التعلّم الذاتي، النوايا التحليلية)، والأدوات الأساسية، والمصادقة والمزامنة السحابية، والترجمة (AR/EN)، والواجهات، بالإضافة إلى مسار CI في [`.github/workflows/ci.yml`](.github/workflows/ci.yml):

```bash
# التحليل الساكن الصارم
dart analyze --fatal-infos

# تشغيل جميع الاختبارات
flutter test
```

---

## البنية المعمارية للمشروع

```text
lib/
├── main.dart                         # نقطة الدخول وتهيئة Supabase وLocalizations وProviders
├── config/
│   ├── supabase_config.dart          # إعداد وتهيئة Supabase السحابي بأمان
│   └── app_theme.dart                # الثيم الفاتح والداكن (Material 3)
├── core/
│   ├── l10n/app_localizations.dart   # نظام الترجمة ثنائي اللغة (AR RTL / EN LTR)
│   └── utils/                        # العملات، التواريخ، التشفير، التحقق، وتنسيق المزامنة
├── data/repositories/
│   ├── local_storage.dart            # واجهة التخزين المحلي (SharedPreferences + InMemory)
│   └── app_repository.dart           # المستودع المعزول لكل حساب + ذاكرة التعلّم + النسخ الاحتياطي
├── models/                           # النماذج غير القابلة للتعديل (Immutable Models)
├── providers/                        # إدارة الحالة (Auth, Transaction, Budget, Category, Theme, AI)
├── services/
│   ├── local_ai/
│   │   ├── financial_text_normalizer.dart  # تطبيع العربية، الأرقام الكلامية، التواريخ النسبية
│   │   ├── on_device_classifier.dart       # مصنّف Multinomial Naive Bayes + Char 3-grams + التعلّم الذاتي
│   │   └── rasidy_local_ai_engine.dart     # المحرك المالي المحلي المدمج (< 100 KB، 11 نية تحليلية)
│   ├── offline_transaction_parser.dart     # محلل العمليات المالية متعدد الجمل
│   └── cloud_sync_service.dart             # واجهة السحابة وتنفيذ Supabase Auth & PostgreSQL Sync
├── widgets/                          # المكونات المشتركة والرسوم البيانية (Donut & Bar Charts)
└── screens/                          # الشاشات وهيكل التنقل السفلي (MainShellScreen)
```

---

## التقنيات والمكتبات المستخدمة

| التقنية / المكتبة | الاستخدام |
| :--- | :--- |
| **Flutter & Dart (Material 3)** | بناء الواجهات متعددة المنصات مع دعم كامل لـ RTL وLTR |
| **Rasidy Local AI Engine** | محرك ذكاء اصطناعي محلي مدمج (< 100 KB) بتعلّم آلي إحصائي وتعلّم ذاتي بدون إنترنت |
| **supabase_flutter** | المصادقة السحابية وتخزين ومزامنة البيانات عبر PostgreSQL + RLS |
| **provider** | إدارة الحالة عبر التطبيق |
| **shared_preferences** | التخزين المحلي الدائم (Offline-First) وذاكرة التعلّم الشخصي |
| **intl & flutter_localizations** | تنسيق الأرقام والعملات والتعريب ثنائي اللغة |
| **crypto & uuid** | تشفير كلمات المرور وتوليد المعرّفات الفريدة |
