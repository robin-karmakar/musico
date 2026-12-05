import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:audio_service/audio_service.dart';
import 'services/audio_handler.dart';

import 'services/link_intake.dart';
import 'app_state.dart';
import 'controllers/history_controller.dart';
import 'controllers/home_feed.dart';
import 'controllers/library_controller.dart';
import 'controllers/playback_controller.dart';
import 'controllers/search_state.dart';
import 'controllers/sleep_timer.dart';
import 'pages/root_page.dart';
import 'splash_screen.dart';
import 'controllers/local_library.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF161616),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize app controllers
  userLibrary = LibraryController();
  await userLibrary.init();

  history = HistoryController();
  await history.init();

  homeFeed = HomeFeed();
  await homeFeed.init();

  playback = PlaybackController();
  // Notification / lock screen / headset buttons (previous, play/pause, next)
  audioHandler = await AudioService.init(
    builder: () => MusicAudioHandler(playback),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.example.my_music.channel.audio',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
    ),
  );
  await playback.restoreSession();

  searchState = SearchState();
  sleepTimer = SleepTimer();

  localLibrary = LocalLibrary();
  runApp(const MyApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    LinkIntake.init();
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final ThemeData _theme = _buildTheme();

  static ThemeData _buildTheme() {
    final base = ColorScheme.fromSeed(
      seedColor: const Color(0xFFE53935),
      brightness: Brightness.dark,
    );

    final scheme = base.copyWith(
      primary: Colors.white,
      onPrimary: Colors.black,
      secondary: const Color(0xFFFF5252),
      surface: Colors.black,
      onSurface: Colors.white,
      onSurfaceVariant: const Color(0xFFAAAAAA),
      primaryContainer: const Color(0xFF2B2B2B),
      onPrimaryContainer: Colors.white,
      surfaceContainerHighest: const Color(0xFF2A2A2A),
      surfaceContainerHigh: const Color(0xFF242424),
      surfaceContainer: const Color(0xFF1C1C1C),
      surfaceContainerLow: const Color(0xFF141414),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.black,
      splashFactory: InkRipple.splashFactory,

      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),

      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF161616),
        surfaceTintColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        height: 64,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? Colors.white
                : const Color(0xFFAAAAAA),
          ),
        ),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 26,
            color: states.contains(WidgetState.selected)
                ? Colors.white
                : const Color(0xFFAAAAAA),
          ),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: const Color(0xFF2A2A2A),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        labelStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
      ),

      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Color(0xFF212121),
      ),

      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Color(0xFF1C1C1C),
        surfaceTintColor: Colors.transparent,
      ),

      popupMenuTheme: const PopupMenuThemeData(
        color: Color(0xFF282828),
        surfaceTintColor: Colors.transparent,
      ),

      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),

      sliderTheme: const SliderThemeData(
        trackHeight: 3,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MUSICO',
      debugShowCheckedModeBanner: false,
      theme: _theme,
      darkTheme: _theme,
      themeMode: ThemeMode.dark,

      // Show splash screen first
      home: SplashScreen(
        onDone: (context) {
          Navigator.of(context).pushReplacement(
            PageRouteBuilder(
              transitionDuration:
                  const Duration(milliseconds: 600),
              pageBuilder: (_, __, ___) => const RootPage(),
              transitionsBuilder: (_, animation, __, child) {
                return FadeTransition(
                  opacity: animation,
                  child: child,
                );
              },
            ),
          );
        },
      ),
    );
  }
}