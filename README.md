<div align="center">
  <img src="icon/logo.png" alt="شعار تطبيق رصيدي" width="120" />
  <h1>رصيدي (Rasidy)</h1>
  <p><strong>تطبيق Flutter عربي (RTL) ذكي لإدارة المصروفات والدخل والميزانية الشهرية بمساعد مالي مدعوم بـ Gemini AI</strong></p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/Dart-3.10+-0175C2?logo=dart&logoColor=white" alt="Dart" />
    <img src="https://img.shields.io/badge/State-Provider-2F8F83" alt="Provider" />
    <img src="https://img.shields.io/badge/UI-Material%203%20%7C%20RTL-2F8F83" alt="Material 3 RTL" />
    <img src="https://img.shields.io/badge/AI-Gemini%202.5%20Flash%20%2B%20Offline-4285F4?logo=google&logoColor=white" alt="Gemini AI" />
  </p>
</div>

---

## نظرة عامة على المشروع

**رصيدي (Rasidy)** هو تطبيق متكامل لإدارة الأموال الشخصية (مُصمّم بعناية للطلاب الجامعيين والمستخدمين العرب)، يجمع بين بساطة تسجيل العمليات المالية اليومية وقوة الذكاء الاصطناعي لتحليل المصروفات وتحويل الرسائل العادية باللهجة اليومية (مثل: *«اتغديت ب 1500 وباص ب 300»*) إلى معاملات مصنّفة وجاهزة للحفظ بضغطة زر — حتى عند انقطاع الإنترنت بفضل المحلل المحلي الاحتياطي.

---

## لقطات من التطبيق (Screenshots)

<div align="center">

| الترحيب (Onboarding) | الشاشة الرئيسية (Home) | المساعد الذكي (AI Assistant) |
| :---: | :---: | :---: |
| <img src="docs/screenshots/onboarding.png" alt="شاشة الترحيب" width="240" /> | <img src="docs/screenshots/home.png" alt="الشاشة الرئيسية" width="240" /> | <img src="docs/screenshots/ai_assistant.png" alt="المساعد الذكي" width="240" /> |

| الإحصائيات والتقارير (Statistics) | إدارة التصنيفات (Categories) | الإعدادات (Settings) | الملف الشخصي (Profile) |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/statistics.png" alt="الإحصائيات" width="200" /> | <img src="docs/screenshots/categories.png" alt="التصنيفات" width="200" /> | <img src="docs/screenshots/settings.png" alt="الإعدادات" width="200" /> | <img src="docs/screenshots/profile.png" alt="الملف الشخصي" width="200" /> |

</div>

---

## المميزات الرئيسية

- **تخزين محلي دائم وعزل كامل بين الحسابات:** حفظ تلقائي للعمليات، الميزانيات، التصنيفات، وسجل المحادثة محلياً (Android / iOS / Windows / Web) عبر طبقة `AppRepository`، مع دعم الدخول المباشر بدون حساب (وضع ضيف محلي) وتشفير كلمات المرور بـ `SHA-256 + Salt`.
- **إدارة عمليات شاملة:** إضافة وتعديل وحذف العمليات مع زر **تراجع (Undo)** والسحب للحذف، اختيار التاريخ والوقت، عنوان مستقل وملاحظات، دعم الأرقام العربية (`١٥٠٠`) والكسور العشرية، بحث شامل، فلاتر حسب الشهر والنوع والتصنيف، وتجميع يومي (`اليوم`، `أمس`...).
- **ميزانية شهرية وتصنيفات مرنة:** تحديد ميزانية شهرية كلية + حدود فرعية لكل تصنيف مرتبطة بمصروفات الشهر المحدد، مع شريط تقدم وتنبيهات عند 80% وعند التجاوز، وإدارة كاملة لتصنيفات **المصروفات والدخل**.
- **إحصائيات ورسوم بيانية تفاعلية:** رسم دائري (Donut Chart) لتوزيع المصروفات حسب التصنيف مع النسب المئوية، ورسم أعمدة لمقارنة الدخل والمصروفات عبر آخر 6 أشهر، ومعدل الصرف اليومي.
- **مساعد مالي ذكي (Gemini AI + Offline Fallback):**
  - محادثة متعددة الأدوار (بذاكرة) تقرأ وضعك المالي الفعلي وتصنيفاتك المخصصة.
  - استخراج عملية واحدة أو عدة عمليات من رسالة واحدة مع إمكانية التعديل قبل الحفظ.
  - محلل محلي احتياطي يعمل تلقائياً بدون إنترنت عند انقطاع الشبكة أو غياب المفتاح.
- **تجربة عربية أصلية (RTL) وتخصيص كامل:** دعم رسمي للغة العربية (`flutter_localizations`)، مظهر فاتح / داكن / تلقائي حسب النظام، تعدد العملات (`ر.ي`، `ر.س`، `د.إ`، `ج.م`، `$`) مع فواصل الآلاف، ونسخ احتياطي واستعادة بصيغة `JSON`.

---

## المتطلبات المسبقة (Prerequisites)

- **Flutter SDK** الإصدار `3.38+` (تم الاختبار على Flutter `3.47.5` وDart `3.13.4`).
- **Android Studio / Visual Studio** (لبناء Android أو Windows) أو **Chrome** (للتشغيل على Web).
- *(اختياري)* مفتاح **Google Gemini API** من [Google AI Studio](https://aistudio.google.com/) أو رابط خادم وسيط (Proxy).

---

## طريقة تثبيت وتشغيل المشروع

### 1. استنساخ المستودع وتثبيت الحزم

```bash
git clone https://github.com/hadyue1000-prog/Raseedi-Expense-Tracker.git
cd Raseedi-Expense-Tracker
flutter pub get
```

### 2. تشغيل التطبيق

#### أ) التشغيل المباشر (يعمل بالمحلل المحلي بدون مفتاح API)
```bash
# على الجهاز الافتراضي أو المحاكي
flutter run

# أو تحديد منصة معينة
flutter run -d windows
flutter run -d chrome
flutter run -d android
```

#### ب) التشغيل مع Gemini API (للتطوير المحلي — آمن بدون رفع المفتاح)
> ⚠️ **ملاحظة أمنية:** لا تقم أبداً برفع ملف `.env` إلى Git أو إضافته إلى `assets` في `pubspec.yaml`.

```bash
flutter run --dart-define=GEMINI_API_KEY=YOUR_GEMINI_API_KEY
```

*(يمكنك أيضاً إدخال المفتاح أو رابط الخادم الوسيط مباشرة من داخل التطبيق عبر: **الإعدادات ← إعدادات اتصال المساعد الذكي**).*

#### ج) التشغيل للإنتاج عبر خادم وسيط (Backend Proxy — موصى به للمتاجر)
انشر ملف [`docs/gemini_proxy_worker.js`](docs/gemini_proxy_worker.js) على **Cloudflare Workers** وأضف المفتاح كـ Secret على الخادم، ثم شغّل أو ابنِ التطبيق كالتالي:
```bash
flutter build apk --release --dart-define=GEMINI_PROXY_URL=https://your-worker.workers.dev
```

---

## الفحص والاختبارات (Analysis & Testing)

يحتوي المشروع على **29 اختباراً آلياً** (Unit Tests، وMocked API Service Tests، وWidget Tests) بالإضافة إلى مسار CI في [`.github/workflows/ci.yml`](.github/workflows/ci.yml):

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
├── main.dart                     # نقطة الدخول وتهيئة Localizations وProviders
├── config/
│   ├── api_config.dart           # إعدادات Gemini API والخادم الوسيط (Proxy)
│   └── app_theme.dart            # الهوية البصرية والثيم الفاتح والداكن (Material 3)
├── core/utils/
│   ├── currency_formatter.dart   # تنسيق العملات وفواصل الآلاف وتحويل الأرقام العربية
│   ├── date_formatter.dart       # تنسيق ومقارنة الأشهر والأيام بالعربية
│   ├── password_hasher.dart      # تشفير كلمات المرور محلياً بـ SHA-256 + Salt
│   ├── session_helper.dart       # تنسيق تحميل وعزل بيانات المستخدم عند الدخول والخروج
│   └── validators.dart           # قواعد التحقق الموحّدة للنماذج
├── data/repositories/
│   ├── local_storage.dart        # واجهة التخزين المحلي (SharedPreferences + InMemory)
│   └── app_repository.dart       # المستودع المعزول لكل حساب + النسخ الاحتياطي JSON
├── models/                       # نماذج البيانات غير القابلة للتعديل (Immutable Models)
├── providers/                    # إدارة الحالة (Auth, Transaction, Budget, Category, Theme, AI)
├── services/
│   ├── ai_service.dart           # واجهة مجردة لخدمة الذكاء الاصطناعي
│   ├── gemini_service.dart       # تنفيذ Gemini API مع SSE Streaming وحقن http.Client
│   └── offline_transaction_parser.dart # محلل عربي محلي يعمل بدون إنترنت
├── widgets/                      # المكونات المشتركة والرسوم البيانية (Donut & Bar Charts)
└── screens/                      # الشاشات وهيكل التنقل السفلي (MainShellScreen)
```

---

## التقنيات والمكتبات المستخدمة

| التقنية / المكتبة | الاستخدام |
| :--- | :--- |
| **Flutter & Dart (Material 3)** | بناء الواجهات متعددة المنصات مع دعم كامل لاتجاه RTL |
| **provider** | إدارة الحالة عبر التطبيق |
| **shared_preferences** | التخزين المحلي الدائم متعدد المنصات |
| **http** | الاتصال بخدمة Gemini API ودعم البث (SSE) |
| **intl** | تنسيق الأرقام والعملات والتعريب |
| **crypto & uuid** | تشفير كلمات المرور وتوليد المعرّفات الفريدة |
| **flutter_localizations** | تعريب مكونات النظام ومحددات التاريخ والوقت |

---

## فريق التطوير

- **م. مهند هاني** — مطور التطبيق
- **م. هادي محمد** — مطور التطبيق
- **م. محمد عدنان** — مطور التطبيق
