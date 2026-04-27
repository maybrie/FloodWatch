import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:floodwatch/auth_service.dart';
import 'package:floodwatch/login_screen.dart';
import 'package:floodwatch/main_wrapper.dart';
import 'package:floodwatch/register_screen.dart';
import 'package:floodwatch/screens/dashboard_screen.dart';
import 'package:floodwatch/screens/login_screen.dart';
import 'package:floodwatch/services/admin_alert_service.dart';
import 'package:floodwatch/services/notification_service.dart';
import 'package:floodwatch/splash_screen.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const String supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://mfhqnwarczkhvncnqqjm.supabase.co',
);
const String supabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1maHFud2FyY3praHZuY25xcWptIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzY3MTE3NzMsImV4cCI6MjA5MjI4Nzc3M30.jZMRv_vGrC_fiJRUg_p7qrbpRSKdFR_dJUP9cLiG-gk',
);
const bool enableEmbeddedVideos = bool.fromEnvironment(
  'ENABLE_EMBEDDED_VIDEOS',
  defaultValue: true,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  if (supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  }

  await NotificationService.initialize();
  await AdminAlertService.initialize();
  await AdminAlertService.clearAllAlerts(); // Clear any existing test/seed alerts
  await AuthService().initializeDatabase();

  final String? currentSession = await AuthService().getCurrentSession();
  final String currentRole = await AuthService().getCurrentSessionRole();
  final String destinationRoute = currentSession == null
      ? '/login'
      : (currentRole == 'admin' ? '/admin/dashboard' : '/home');

  runApp(
    FloodwatchApp(
      enableEmbeddedVideos: enableEmbeddedVideos,
      destinationRoute: destinationRoute,
    ),
  );
}

class FloodwatchApp extends StatelessWidget {
  const FloodwatchApp({
    super.key,
    this.enableEmbeddedVideos = true,
    this.destinationRoute = '/login',
  });

  final bool enableEmbeddedVideos;
  final String destinationRoute;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Floodwatch',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFF0D1B2A),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00BCD4),
          brightness: Brightness.dark,
        ),
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: Color(0xFFE6F7FF),
          contentTextStyle: TextStyle(
            color: Color(0xFF0A2239),
            fontWeight: FontWeight.w700,
            fontSize: 14,
          ),
          behavior: SnackBarBehavior.floating,
          elevation: 6,
          showCloseIcon: true,
          closeIconColor: Color(0xFF0A2239),
        ),
      ),
      initialRoute: '/splash',
      routes: <String, WidgetBuilder>{
        '/splash': (BuildContext context) =>
            SplashScreen(nextRoute: destinationRoute),
        '/login': (BuildContext context) => const LoginScreen(),
        '/register': (BuildContext context) => const RegisterScreen(),
        '/home': (BuildContext context) => const MainScreen(),
        '/admin/login': (BuildContext context) => const AdminLoginScreen(),
        '/admin/dashboard': (BuildContext context) =>
            const AdminDashboardScreen(),
      },
    );
  }
}
