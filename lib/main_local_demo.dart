// Debug-only, local Firebase demonstration. No production Firebase options.
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/config/admin_runtime.dart';
import 'core/config/ai_access_policy.dart';
import 'core/config/app_feature_flags.dart';
import 'core/widgets/startup_error_app.dart';
import 'features/premium/providers/play_billing_providers.dart';
import 'features/premium/providers/premium_providers.dart';
import 'shared/data/shared_preferences_theme_store.dart';
import 'shared/providers/theme_mode_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kDebugMode) {
    throw UnsupportedError('The local demo must run in debug mode.');
  }
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: 'demo-key',
          appId: '1:1234567890:android:healthmatelocaldemo',
          messagingSenderId: '1234567890',
          projectId: 'demo-healthmate-admin',
        ),
      );
      await FirebaseAuth.instance.useAuthEmulator(
        '127.0.0.1',
        9098,
        automaticHostMapping: false,
      );
      FirebaseFirestore.instance.useFirestoreEmulator(
        '127.0.0.1',
        8092,
        automaticHostMapping: false,
      );
    }
    // Fail closed if another entry point initialized Firebase in this process.
    if (Firebase.app().options.projectId != 'demo-healthmate-admin') {
      throw StateError('Local demo cannot use a production Firebase project.');
    }
    // This public fixture account exists only in the local Auth Emulator.
    await FirebaseAuth.instance
        .signInWithEmailAndPassword(
          email: 'member@healthmate.local',
          password: 'LocalHealthMate!2026',
        )
        .timeout(const Duration(seconds: 12));
    final themeStore = SharedPreferencesThemeStore();
    final initialTheme = await loadThemeMode(themeStore);
    runApp(
      _demoLabel(
        ProviderScope(
          overrides: [
            themePreferenceStoreProvider.overrideWithValue(themeStore),
            initialThemeModeProvider.overrideWithValue(initialTheme),
            adminControlsEnabledProvider.overrideWithValue(true),
            appFeatureFlagsProvider.overrideWithValue(const AppFeatureFlags()),
            aiAccessProvider.overrideWithValue(
              const AiAccess(
                allowed: false,
                message: 'AI không có trong bản demo cục bộ miễn phí.',
              ),
            ),
            playBillingEnabledProvider.overrideWithValue(false),
            premiumDemoEnabledProvider.overrideWithValue(false),
          ],
          child: const HealthMateApp(),
        ),
      ),
    );
  } catch (_) {
    runApp(_demoLabel(StartupErrorApp(onRetry: main)));
  }
}

Widget _demoLabel(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Banner(
    message: 'DEMO LOCAL',
    location: BannerLocation.topEnd,
    color: const Color(0xFF444444),
    child: child,
  ),
);
