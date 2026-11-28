import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../features/auth/providers/auth_providers.dart';
import 'admin_runtime.dart';

typedef ManagedRow = ({String id, Map<String, dynamic> data});

abstract interface class ManagedContentRepository {
  Stream<List<ManagedRow>> watch(String kind);
}

class FirebaseManagedContentRepository implements ManagedContentRepository {
  FirebaseManagedContentRepository(this.db);
  final FirebaseFirestore db;
  @override
  Stream<List<ManagedRow>> watch(String kind) {
    late StreamController<List<ManagedRow>> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub;
    Timer? timer;
    controller = StreamController<List<ManagedRow>>(
      onListen: () {
        timer = Timer(
          const Duration(seconds: 15),
          () => controller.addError(
            TimeoutException(
              'Chưa xác nhận được nội dung máy chủ. Hãy kiểm tra mạng.',
            ),
          ),
        );
        sub = db
            .collection(kind)
            .limit(201)
            .snapshots(includeMetadataChanges: true)
            .listen(
              (s) {
                if (s.metadata.isFromCache || s.metadata.hasPendingWrites) {
                  return;
                }
                timer?.cancel();
                if (s.size > 200) {
                  controller.addError(
                    const FormatException('Nội dung vượt giới hạn đồng bộ.'),
                  );
                  return;
                }
                controller.add([
                  for (final d in s.docs) (id: d.id, data: d.data()),
                ]);
              },
              onError: (Object error, StackTrace stack) {
                timer?.cancel();
                controller.addError(error, stack);
              },
            );
      },
      onPause: () => sub?.pause(),
      onResume: () => sub?.resume(),
      onCancel: () async {
        timer?.cancel();
        await sub?.cancel();
      },
    );
    return controller.stream;
  }
}

final managedContentRepositoryProvider = Provider<ManagedContentRepository>(
  (ref) => FirebaseManagedContentRepository(FirebaseFirestore.instance),
);
final managedContentProvider = StreamProvider.autoDispose
    .family<List<ManagedRow>, String>((ref, kind) {
      if (![
        'workout_programs',
        'workout_movements',
        'quest_templates',
      ].contains(kind)) {
        throw ArgumentError('Unsupported managed content');
      }
      if (!ref.watch(adminControlsEnabledProvider)) {
        return Stream.value(const []);
      }
      final user = ref.watch(authSessionProvider).value;
      if (user?.emailVerified != true) return Stream.value(const []);
      return ref.watch(managedContentRepositoryProvider).watch(kind);
    }, retry: (_, _) => null);
