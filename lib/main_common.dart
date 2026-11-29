import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:audioplayers/audioplayers.dart';
import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:outcall/features/hunting_log/data/local_hunting_log_repository.dart';
import 'package:outcall/di_providers.dart';
import 'package:outcall/core/theme/theme_notifier.dart';
import 'package:outcall/features/splash/presentation/splash_screen.dart';
import 'package:outcall/features/library/data/reference_database.dart';
import 'package:outcall/config/app_config.dart';
import 'package:outcall/core/utils/app_logger.dart';
import 'package:outcall/core/widgets/global_error_view.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:outcall/l10n/app_localizations.dart';
import 'package:outcall/core/services/analytics_service.dart';
import 'package:outcall/core/services/notification_service.dart';
import 'package:outcall/core/theme/app_colors.dart';
import 'package:outcall/features/settings/presentation/controllers/settings_controller.dart';

import 'package:outcall/core/services/simple_storage.dart';
import 'package:outcall/core/services/remote_config/remote_config_service.dart';
import 'package:outcall/core/services/live_activity_session_service.dart';
import 'package:outcall/core/widgets/in_app_dynamic_island_overlay.dart';
import 'package:outcall/features/profile/presentation/controllers/profile_controller.dart';
import 'package:outcall/features/daily_challenge/presentation/controllers/daily_challenge_controller.dart';
import 'package:outcall/features/daily_challenge/presentation/daily_challenge_screen.dart';
import 'package:outcall/features/leaderboard/presentation/global_leaderboard_screen.dart';
import 'package:outcall/features/leaderboard/presentation/leaderboard_screen.dart';
import 'package:outcall/features/profile/presentation/profile_screen.dart';
import 'package:outcall/features/recording/presentation/recorder_page.dart';
import 'package:outcall/features/recording/presentation/controllers/recording_controller.dart';
// removed revenuecat

final RouteObserver<ModalRoute<void>> routeObserver = RouteObserver<ModalRoute<void>>();
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<void> mainCommon() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb) {
    FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  }

  await _configurePlatform();

  await ReferenceDatabase.init();

  final container = ProviderContainer(
    overrides: [
      AppConfig.provider.overrideWithValue(AppConfig.instance),
    ],
  );

  // Spin up and dynamically cache the platform environment dependencies (Firebase, etc.)
  final env = await container.read(asyncPlatformEnvironmentProvider.future);

  _setupErrorHandling(env.isFirebaseEnabled);

  // Initialize Desktop sqlite
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  // Launch non-blocking background initialization tasks after first frame
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    if (env.isFirebaseEnabled) {
      container.read(remoteConfigServiceProvider).initialize().catchError((e) {
        AppLogger.d('RemoteConfig init error: $e');
      });
      AnalyticsService.initialize();
      final notifService = NotificationService(
        SharedPrefsStorage(env.sharedPreferences),
      );
      notifService.initialize().catchError((e) {
        AppLogger.d('NotificationService init error: $e');
      });
    }

    try {
      final huntingLogRepo = LocalHuntingLogRepository();
      await huntingLogRepo.initialize();
    } catch (e) {
      AppLogger.d('HuntingLog DB init failed: $e');
    }

    try {
      container.read(offlineSyncServiceProvider);
    } catch (e) {
      AppLogger.d('OfflineSyncService init failed: $e');
    }

    // Companion Live Activity (Dynamic Island / lock screen) — iOS only,
    // no-ops elsewhere and when the user has Live Activities disabled.
    if (!kIsWeb && Platform.isIOS) {
      unawaited(LiveActivitySessionService.instance.beginSession());

      // Listen for deep link taps from Dynamic Island / Lock Screen.
      LiveActivitySessionService.instance.urlSchemeStream().listen((data) {
        final uri = Uri.tryParse(data.url ?? '');
        if (uri == null) return;
        final host = uri.host;
        final animalId = uri.queryParameters['animalId'];
        final navState = appNavigatorKey.currentState;
        if (navState == null) return;

        final profile = container.read(profileNotifierProvider).profile;
        final userId = profile?.id ?? 'guest';

        if (host == 'record' || uri.path == '/record') {
          if (animalId != null && animalId.isNotEmpty) {
            container.read(selectedCallIdProvider.notifier).setCallId(animalId);
          }
          navState.push(
            MaterialPageRoute(
              builder: (_) => RecorderPage(
                userId: userId,
                preselectedAnimalId: animalId,
              ),
            ),
          );
        } else if (host == 'challenge' || uri.path == '/challenge') {
          navState.push(
            MaterialPageRoute(
              builder: (_) => DailyChallengeScreen(userId: userId),
            ),
          );
        } else if (host == 'leaderboard' || uri.path == '/leaderboard') {
          if (animalId != null && animalId.isNotEmpty) {
            final call = ReferenceDatabase.getById(animalId);
            navState.push(
              MaterialPageRoute(
                builder: (_) => LeaderboardScreen(
                  animalId: animalId,
                  animalName: call.animalName.isNotEmpty ? call.animalName : 'Call Leaderboard',
                ),
              ),
            );
          } else {
            navState.push(
              MaterialPageRoute(
                builder: (_) => const GlobalLeaderboardScreen(),
              ),
            );
          }
        } else if (host == 'profile' || uri.path == '/profile') {
          navState.push(
            MaterialPageRoute(
              builder: (_) => ProfileScreen(userId: userId),
            ),
          );
        }
      });

      // Sync streak and daily challenge context with Live Activity & Widgets.
      container.listen(profileNotifierProvider, (prev, next) {
        final streak = next.profile?.currentStreak ?? 0;
        LiveActivitySessionService.instance.updateSessionContext(streak: streak);
        LiveActivitySessionService.instance.syncHomeWidgetData(streak: streak);
      });

      container.listen(dailyChallengeProvider, (prev, next) {
        next.whenData((challenge) {
          if (challenge != null) {
            final title = '${challenge.animalName} — ${challenge.callType}';
            LiveActivitySessionService.instance.updateSessionContext(
              subtitle: 'Daily Challenge: ${challenge.animalName}',
              link: 'outcall://challenge',
            );
            LiveActivitySessionService.instance.syncHomeWidgetData(challengeTitle: title);
          }
        });
      });

      // End the companion activity when the user signs out. The initial
      // emission is skipped so an already-signed-out launch still starts it.
      container
          .read(authRepositoryProvider)
          .authStateChanges
          .skip(1)
          .listen((user) {
        if (user == null) {
          unawaited(LiveActivitySessionService.instance.endSession());
        }
      });
    }
  });

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const HuntingCallsApp(),
    ),
  );
}

// ---------------------------------------------------------------------------
// Private helpers — extracted for readability, logic unchanged
// ---------------------------------------------------------------------------

/// Allow all orientations (important for tablets).
Future<void> _configurePlatform() async {
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  if (!kIsWeb && Platform.isIOS) {
    try {
      await AudioPlayer.global.setAudioContext(
        AudioContext(
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.playAndRecord,
            options: const {
              AVAudioSessionOptions.defaultToSpeaker,
              AVAudioSessionOptions.allowBluetooth,
              AVAudioSessionOptions.allowBluetoothA2DP,
              AVAudioSessionOptions.allowAirPlay,
            },
          ),
        ),
      );
    } catch (e) {
      AppLogger.d('iOS AudioContext setup notice: $e');
    }
  }
}

/// Wire up global error handlers, routing to Crashlytics when available.
void _setupErrorHandling(bool firebaseReady) {
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    if (firebaseReady && (Platform.isAndroid || Platform.isIOS)) {
      FirebaseCrashlytics.instance.recordFlutterFatalError(details);
    }
  };

  ErrorWidget.builder = (FlutterErrorDetails details) {
    if (firebaseReady && (Platform.isAndroid || Platform.isIOS)) {
      FirebaseCrashlytics.instance.recordFlutterError(details);
    }
    return GlobalErrorView(details: details);
  };

  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.e('Uncaught async error', error, stack);
    if (firebaseReady && (Platform.isAndroid || Platform.isIOS)) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    }
    return true;
  };
}

// ---------------------------------------------------------------------------
// Root widget
// ---------------------------------------------------------------------------

class HuntingCallsApp extends ConsumerStatefulWidget {
  const HuntingCallsApp({super.key});

  @override
  ConsumerState<HuntingCallsApp> createState() => _HuntingCallsAppState();
}

class _HuntingCallsAppState extends ConsumerState<HuntingCallsApp> {
  bool _cleanupDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_cleanupDone) {
        _cleanupDone = true;
        _cleanupOldRecordings();
      }
    });
  }

  void _cleanupOldRecordings() {
    try {
      final recorderService = ref.read(audioRecorderServiceProvider);
      recorderService.cleanupOldFiles();
    } catch (e) {
      AppLogger.d('Startup: Cleanup failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(themeNotifierProvider);
    final themeNotifier = ref.read(themeNotifierProvider.notifier);
    final themeMode = ref.watch(themeModeProvider);

    // Wire up high-contrast mode and live activities setting from settings
    final settingsAsync = ref.watch(settingsNotifierProvider);
    settingsAsync.whenData((settings) {
      AppColors.setHighContrast(settings.highContrast);
      if (!kIsWeb && Platform.isIOS) {
        LiveActivitySessionService.instance.setEnabled(settings.liveActivitiesEnabled);
      }
    });

    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: AppConfig.instance.appName,
      debugShowCheckedModeBanner: false,
      theme: themeNotifier.lightTheme,
      darkTheme: themeNotifier.darkTheme,
      themeMode: themeMode,
      // Clamp text scaling to prevent layout overflow on large accessibility
      // settings, while still allowing moderate enlargement (up to 1.35x).
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        final clampedScaler = mediaQuery.textScaler.clamp(
          minScaleFactor: 0.8,
          maxScaleFactor: 1.35,
        );
        return MediaQuery(
          data: mediaQuery.copyWith(textScaler: clampedScaler),
          child: InAppDynamicIslandOverlay(child: child!),
        );
      },
      localizationsDelegates: const [
        S.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: S.supportedLocales,
      navigatorObservers: [routeObserver],
      home: const SplashScreen(),
    );
  }
}
