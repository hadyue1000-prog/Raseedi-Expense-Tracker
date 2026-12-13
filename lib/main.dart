import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'config/app_theme.dart';
import 'config/supabase_config.dart';
import 'core/l10n/app_localizations.dart';
import 'data/repositories/app_repository.dart';
import 'data/repositories/local_storage.dart';
import 'providers/ai_assistant_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/category_provider.dart';
import 'providers/debt_provider.dart';
import 'providers/recurring_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/transaction_provider.dart';
import 'screens/splash_screen.dart';
import 'services/cloud_sync_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPreferencesStorage.create();
  final repository = AppRepository(storage);

  // تهيئة Supabase المدمج بأمان عند بدء التشغيل (البيانات محمية بـ RLS)
  await SupabaseConfig.initializeIfConfigured();

  runApp(RasidiApp(repository: repository));
}

class RasidiApp extends StatelessWidget {
  final AppRepository repository;
  final RasidyLocalAiEngine? localAiEngine;
  final CloudSyncService? cloudSyncService;
  final Widget? homeOverride;

  const RasidiApp({
    super.key,
    required this.repository,
    this.localAiEngine,
    this.cloudSyncService,
    this.homeOverride,
  });

  @override
  Widget build(BuildContext context) {
    final cloudService = cloudSyncService ?? SupabaseCloudSyncService();

    return MultiProvider(
      providers: [
        Provider<AppRepository>.value(value: repository),
        Provider<CloudSyncService>.value(value: cloudService),
        ChangeNotifierProvider(create: (_) => ThemeProvider(repository)),
        ChangeNotifierProvider(
          create: (_) =>
              AuthProvider(repository, cloudSyncService: cloudService),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              CategoryProvider(repository, cloudSyncService: cloudService),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              TransactionProvider(repository, cloudSyncService: cloudService),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              BudgetProvider(repository, cloudSyncService: cloudService),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              DebtProvider(repository, cloudSyncService: cloudService),
        ),
        ChangeNotifierProvider(
          create: (_) =>
              RecurringProvider(repository, cloudSyncService: cloudService),
        ),
        ChangeNotifierProvider(
          create: (_) => AiAssistantProvider(
            repository,
            localEngine: localAiEngine,
          ),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            title: themeProvider.isArabic ? 'رصيدي' : 'Rasidy',
            debugShowCheckedModeBanner: false,
            locale: themeProvider.locale,
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            themeMode: themeProvider.themeMode,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: homeOverride ?? const SplashScreen(),
          );
        },
      ),
    );
  }
}
