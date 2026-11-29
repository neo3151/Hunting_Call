import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:outcall/di_providers.dart';
import 'package:outcall/features/auth/domain/entities/auth_user.dart';
import 'package:outcall/features/auth/domain/repositories/auth_repository.dart';
import 'package:outcall/features/auth/domain/usecases/get_auth_state_stream.dart';
import 'package:outcall/features/auth/domain/usecases/sign_out.dart';
import 'package:outcall/features/auth/presentation/controllers/auth_controller.dart';
import 'package:outcall/features/payment/data/payment_repository.dart';
import 'package:outcall/features/payment/domain/repositories/payment_repository.dart';
import 'package:outcall/features/payment/presentation/paywall_screen.dart';
import 'package:outcall/features/rating/data/backend_rating_service.dart';
import 'package:outcall/features/settings/domain/settings_model.dart';
import 'package:outcall/features/settings/presentation/controllers/settings_controller.dart';
import 'package:outcall/features/settings/presentation/privacy_policy_screen.dart';
import 'package:outcall/features/settings/presentation/settings_screen.dart';
import 'package:outcall/l10n/app_localizations.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

class _MockPaymentRepository extends Mock implements PaymentRepository {}

class _FakeSettingsNotifier extends SettingsNotifier {
  @override
  Future<AppSettings> build() async => const AppSettings();
}

void main() {
  group('Backend URL Migration (benchmarkappsllc.com)', () {
    test('BackendRatingService.sanitizeUrl rewrites legacy outcallbackend.xyz URLs', () {
      expect(
        BackendRatingService.sanitizeUrl('https://outcallbackend.xyz'),
        'https://benchmarkappsllc.com',
      );
      expect(
        BackendRatingService.sanitizeUrl('https://outcallbackend.xyz/'),
        'https://benchmarkappsllc.com',
      );
      expect(
        BackendRatingService.sanitizeUrl(''),
        'https://benchmarkappsllc.com',
      );
    });

    test('BackendRatingService.sanitizeUrl normalizes benchmarkappsllc.com variants', () {
      expect(
        BackendRatingService.sanitizeUrl('https://benchmarkappsllc.com/'),
        'https://benchmarkappsllc.com',
      );
      expect(
        BackendRatingService.sanitizeUrl('https://benchmarkappsllc.com:8000/'),
        'https://benchmarkappsllc.com',
      );
      expect(
        BackendRatingService.sanitizeUrl('benchmarkappsllc.com'),
        'https://benchmarkappsllc.com',
      );
    });
  });

  group('iOS App Store Compliance UI & Flows', () {
    testWidgets('PrivacyPolicyScreen renders real newlines (no literal backslash-n) and updated disclosures',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: PrivacyPolicyScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining(r'\n'), findsNothing);
      expect(find.textContaining('benchmarkappsllc.com'), findsOneWidget);
      expect(find.textContaining('Delete Account'), findsWidgets);
    });

    testWidgets('PaywallScreen renders separate Privacy Policy and Terms of Use (EULA) links',
        (tester) async {
      final mockPaymentRepo = _MockPaymentRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            paymentRepositoryProvider.overrideWithValue(mockPaymentRepo),
          ],
          child: const MaterialApp(
            localizationsDelegates: S.localizationsDelegates,
            supportedLocales: S.supportedLocales,
            home: Scaffold(body: PaywallScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Privacy Policy'), findsOneWidget);
      expect(find.text('Terms of Use (EULA)'), findsOneWidget);
      expect(find.text('Restore Purchases'), findsOneWidget);
    });

    testWidgets('SettingsScreen exposes Account -> Delete Account and invokes deleteAccount on confirm',
        (tester) async {
      final mockAuthRepo = _MockAuthRepository();
      const testUser = AuthUser(
        id: 'ios_reviewer_1',
        email: 'reviewer@apple.com',
        displayName: 'App Reviewer',
        isAnonymous: false,
      );

      when(() => mockAuthRepo.authStateChanges)
          .thenAnswer((_) => Stream.value(testUser));
      when(() => mockAuthRepo.currentUser).thenAnswer((_) async => testUser);
      when(() => mockAuthRepo.ensureTechnicalSession()).thenAnswer((_) async {});
      when(() => mockAuthRepo.isMock).thenReturn(true);
      when(() => mockAuthRepo.deleteAccount()).thenAnswer((_) async {});
      when(() => mockAuthRepo.signOut()).thenAnswer((_) async {});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(mockAuthRepo),
            getAuthStateStreamUseCaseProvider
                .overrideWithValue(GetAuthStateStream(mockAuthRepo)),
            signOutUseCaseProvider.overrideWithValue(SignOut(mockAuthRepo)),
            settingsNotifierProvider.overrideWith(_FakeSettingsNotifier.new),
          ],
          child: const MaterialApp(
            localizationsDelegates: S.localizationsDelegates,
            supportedLocales: S.supportedLocales,
            home: SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll down to ACCOUNT section
      final deleteFinder = find.text('Delete Account');
      await tester.scrollUntilVisible(
        deleteFinder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('ACCOUNT'), findsOneWidget);
      expect(find.text('Sign Out'), findsOneWidget);
      expect(deleteFinder, findsOneWidget);

      // Tap Delete Account -> verify destructive confirmation dialog appears
      await tester.tap(deleteFinder);
      await tester.pumpAndSettle();

      expect(find.text('Delete Account Permanently?'), findsOneWidget);
      expect(find.text('DELETE ACCOUNT'), findsOneWidget);

      // Confirm deletion -> verify repository.deleteAccount() is invoked
      await tester.tap(find.text('DELETE ACCOUNT'));
      await tester.pumpAndSettle();

      verify(() => mockAuthRepo.deleteAccount()).called(1);
    });
  });
}
