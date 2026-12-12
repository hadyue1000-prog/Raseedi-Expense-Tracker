import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'config/app_theme.dart';
import 'data/repositories/app_repository.dart';
import 'data/repositories/local_storage.dart';
import 'providers/ai_assistant_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/category_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/transaction_provider.dart';
import 'screens/splash_screen.dart';
import 'services/ai_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = await SharedPreferencesStorage.create();
  final repository = AppRepository(storage);
  runApp(RasidiApp(repository: repository));
}

class RasidiApp extends StatelessWidget {
  final AppRepository repository;
  final AiService? aiService;
  final Widget? homeOverride;

  const RasidiApp({
    super.key,
    required this.repository,
    this.aiService,
    this.homeOverride,
  });

  @override
  Widget build(BuildContext context) {
    return Provider<AppRepository>.value(
      value: repository,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider(repository)),
          ChangeNotifierProvider(create: (_) => AuthProvider(repository)),
          ChangeNotifierProvider(create: (_) => CategoryProvider(repository)),
          ChangeNotifierProvider(
            create: (_) => TransactionProvider(repository),
          ),
          ChangeNotifierProvider(create: (_) => BudgetProvider(repository)),
          
          ChangeNotifierProvider(
            create: (_) => AiAssistantProvider(
              repository,
              aiService: aiService,
            ),
          ),
        ],
        child: Consumer<ThemeProvider>(
          builder: (context, themeProvider, _) {
            return MaterialApp(
              title: 'رصيدي',
              debugShowCheckedModeBanner: false,
              locale: const Locale('ar'),
              supportedLocales: const [Locale('ar')],
              localizationsDelegates: const [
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
      ),
    );
  }
}
