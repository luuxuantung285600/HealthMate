import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:healthmate/features/auth/models/account_deletion_job.dart';
import 'package:healthmate/features/auth/models/auth_user.dart';
import 'package:healthmate/features/auth/providers/auth_providers.dart';
import 'package:healthmate/features/profile/models/profile_failure.dart';
import 'package:healthmate/features/profile/providers/profile_providers.dart';

import 'support/fake_account_data_repository.dart';
import 'support/fake_auth_repository.dart';
import 'support/fake_health_profile_repository.dart';
import 'support/test_app.dart';

class _StartupAccountData extends FakeAccountDataRepository {
  final watchedUids = <String>[];
  bool failFirstCheck = false;
  bool holdFirstCheck = false;
  final firstCheck = StreamController<AccountDeletionJob?>.broadcast();
  final changes = <String, StreamController<AccountDeletionJob?>>{};

  @override
  Stream<AccountDeletionJob?> watchDeletion(String uid) {
    watchedUids.add(uid);
    if (failFirstCheck && watchedUids.length == 1) {
      return Stream.error(
        FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'),
      );
    }
    if (holdFirstCheck && watchedUids.length == 1) return firstCheck.stream;
    final events = changes.putIfAbsent(
      uid,
      () => StreamController<AccountDeletionJob?>.broadcast(),
    );
    return Stream.multi((controller) {
      controller.add(null);
      final subscription = events.stream.listen(
        controller.add,
        onError: controller.addError,
      );
      controller.onCancel = subscription.cancel;
    });
  }

  Future<void> dispose() async {
    await firstCheck.close();
    for (final stream in changes.values) {
      await stream.close();
    }
  }
}

void main() {
  testWidgets('a stalled server account check times out and can retry', (
    tester,
  ) async {
    final account = _StartupAccountData()..holdFirstCheck = true;
    addTearDown(account.dispose);
    final profile = FakeHealthProfileRepository(
      profile: FakeHealthProfileRepository.testProfile,
    );
    await pumpApp(
      tester,
      profileRepository: profile,
      accountDataRepository: account,
      settle: false,
    );
    await tester.pump();
    expect(profile.ensureCalls, 0);
    await tester.pump(profileBootstrapTimeout + const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Chưa thể mở dữ liệu tài khoản'), findsOneWidget);

    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(profile.ensureCalls, 1);
    expect(account.watchedUids.length, 2);
    expect(find.text('Chưa thể mở dữ liệu tài khoản'), findsNothing);
  });

  testWidgets(
    'retrying profile startup does not restart a healthy deletion check',
    (tester) async {
      final account = _StartupAccountData();
      addTearDown(account.dispose);
      final profile = FakeHealthProfileRepository(
        profile: FakeHealthProfileRepository.testProfile,
      )..failure = const ProfileFailure('Không thể kết nối.');
      await pumpApp(
        tester,
        profileRepository: profile,
        accountDataRepository: account,
      );
      expect(find.text('Chưa thể mở dữ liệu tài khoản'), findsOneWidget);
      expect(account.watchedUids, [FakeAuthRepository.testUser.uid]);

      profile.failure = null;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Chưa thể mở dữ liệu tài khoản'), findsNothing);
      expect(profile.ensureCalls, 2);
      expect(account.watchedUids, [FakeAuthRepository.testUser.uid]);
    },
  );

  testWidgets('a failed account check can recover from the startup retry', (
    tester,
  ) async {
    final account = _StartupAccountData()..failFirstCheck = true;
    addTearDown(account.dispose);
    final profile = FakeHealthProfileRepository(
      profile: FakeHealthProfileRepository.testProfile,
    );
    await pumpApp(
      tester,
      profileRepository: profile,
      accountDataRepository: account,
    );
    expect(find.text('Chưa thể mở dữ liệu tài khoản'), findsOneWidget);
    expect(profile.ensureCalls, 0);

    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Chưa thể mở dữ liệu tài khoản'), findsNothing);
    expect(profile.ensureCalls, 1);
    expect(account.watchedUids.length, 2);
  });

  test(
    'account checks follow verified identity without churn or stale UID data',
    () async {
      final auth = StreamController<AuthUser?>();
      final account = _StartupAccountData();
      final container = ProviderContainer(
        overrides: [
          authSessionProvider.overrideWith((ref) => auth.stream),
          accountDataRepositoryProvider.overrideWithValue(account),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await auth.close();
        await account.dispose();
      });
      container.listen(accountDeletionJobProvider, (_, _) {});
      await container.pump();

      auth.add(FakeAuthRepository.testUser);
      await container.pump();
      await container.read(accountDeletionJobProvider.future);
      auth.add(
        const AuthUser(
          uid: 'test-uid',
          email: 'member@example.com',
          emailVerified: true,
          providerIds: ['google.com'],
        ),
      );
      await container.pump();
      expect(account.watchedUids, ['test-uid']);

      auth.add(
        const AuthUser(
          uid: 'another-uid',
          email: 'another@example.com',
          emailVerified: true,
        ),
      );
      await container.pump();
      await container.read(accountDeletionJobProvider.future);
      account.changes['test-uid']!.add(
        AccountDeletionJob(
          uid: 'test-uid',
          state: AccountDeletionState.cleaning,
          checkpoint: 1,
          requestedAt: DateTime(2026),
          updatedAt: DateTime(2026),
        ),
      );
      await container.pump();
      expect(account.watchedUids, ['test-uid', 'another-uid']);
      expect(container.read(accountDeletionJobProvider).value, isNull);

      auth.add(null);
      await container.pump();
      expect(container.read(accountDeletionJobProvider).value, isNull);
    },
  );
}
