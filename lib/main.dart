import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'providers/app_provider.dart';
import 'screens/login_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/tables_screen.dart';
import 'services/api_service.dart';
import 'services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Use bundled font only — no network download needed
  GoogleFonts.config.allowRuntimeFetching = false;

  // Allow all orientations for mobile + tablet
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  await NotificationService.init();

  // Load saved server URL (null = first launch on mobile)
  final savedUrl = await ApiService.loadSavedUrl();

  runApp(PosTabletApp(initialServerUrl: savedUrl));
}

class PosTabletApp extends StatelessWidget {
  final String? initialServerUrl;
  const PosTabletApp({super.key, this.initialServerUrl});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppProvider(initialServerUrl ?? ''),
      child: MaterialApp(
        title: 'سیستەمی چێشتخانە',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        // First launch (no saved URL on mobile) → setup screen
        // Otherwise → try auto-login
        home: initialServerUrl == null
            ? const SetupScreen()
            : const AutoLoginWrapper(),
      ),
    );
  }
}

/// Tries saved credentials silently; falls back to LoginScreen on failure.
class AutoLoginWrapper extends StatefulWidget {
  const AutoLoginWrapper({super.key});

  @override
  State<AutoLoginWrapper> createState() => _AutoLoginWrapperState();
}

class _AutoLoginWrapperState extends State<AutoLoginWrapper> {
  bool _trying = true;

  @override
  void initState() {
    super.initState();
    _tryAutoLogin();
  }

  Future<void> _tryAutoLogin() async {
    final provider = context.read<AppProvider>();
    final creds = await AppProvider.loadSavedCredentials();

    if (creds != null) {
      final success = await provider.login(creds['username']!, creds['password']!);
      if (success && mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const TablesScreen()),
        );
        return;
      }
    }

    if (mounted) setState(() => _trying = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_trying) {
      return const Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF11998e), Color(0xFF38ef7d)],
              ),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                  SizedBox(height: 20),
                  Text('چاوەڕوان بە...', style: TextStyle(color: Colors.white, fontSize: 16)),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return const LoginScreen();
  }
}

/// Material 3 theme shared by every screen.
ThemeData buildAppTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: const Color(0xFF11998e));
  final shape10 = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    textTheme: GoogleFonts.notoKufiArabicTextTheme(),
    scaffoldBackgroundColor: const Color(0xFFF4F6F8),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 2,
      shadowColor: Colors.black26,
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(shape: shape10),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(shape: shape10),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(shape: shape10),
    ),
    chipTheme: const ChipThemeData(showCheckmark: false),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
