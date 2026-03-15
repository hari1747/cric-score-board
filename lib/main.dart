import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/supabase_config.dart';
import 'config/app_colors.dart';
import 'screens/auth/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/home/home_screen.dart';
import 'services/error_log_service.dart';

class _PageDepthObserver extends NavigatorObserver {
  final ValueNotifier<int> depth = ValueNotifier<int>(0);

  @override
  void didPush(Route route, Route? previousRoute) {
    if (route is PageRoute) depth.value++;
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    if (route is PageRoute) depth.value--;
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    // depth stays the same on pushReplacement
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    if (route is PageRoute) depth.value--;
  }
}

final _pageDepthObserver = _PageDepthObserver();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: SupabaseConfig.supabaseUrl,
    anonKey: SupabaseConfig.supabaseAnonKey,
  );

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  // Global error handlers
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    ErrorLogService.logError(
      errorType: 'crash',
      message: details.exceptionAsString(),
      stackTrace: details.stack?.toString(),
      screen: details.library,
    );
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorLogService.logError(
      errorType: 'crash',
      message: error.toString(),
      stackTrace: stack.toString(),
    );
    return true;
  };

  runApp(const ScoreBoardApp());
}

final supabase = Supabase.instance.client;

class ScoreBoardApp extends StatelessWidget {
  const ScoreBoardApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cric Score Board',
      debugShowCheckedModeBanner: false,
      navigatorObservers: [_pageDepthObserver],
      theme: ThemeData(
        fontFamily: 'Rajdhani',
        scaffoldBackgroundColor: AppColors.scaffoldBg,
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF5A623),
          secondary: Color(0xFFBBDEFB),
          surface: Color(0xFF0D1B35),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.appBarBg,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        bottomNavigationBarTheme: const BottomNavigationBarThemeData(
          backgroundColor: AppColors.bottomNavBg,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: Colors.white38,
        ),
        cardTheme: const CardThemeData(
          color: AppColors.cardBg,
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: AppColors.navyCard,
        ),
        bottomSheetTheme: const BottomSheetThemeData(
          backgroundColor: AppColors.navyCard,
        ),
        useMaterial3: true,
      ),
      builder: (context, child) {
        return Stack(
          children: [
            child!,
            Positioned(
              right: 12,
              bottom: 36,
              child: ValueListenableBuilder<int>(
                valueListenable: _pageDepthObserver.depth,
                builder: (context, depth, _) => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.45),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'P$depth',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AuthState>(
      stream: supabase.auth.onAuthStateChange,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }
        final session = supabase.auth.currentSession;
        if (session != null) {
          return const HomeScreen();
        }
        return const LoginScreen();
      },
    );
  }
}
