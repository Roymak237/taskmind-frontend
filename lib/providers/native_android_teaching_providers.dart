import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/native_android_teaching.dart';
import '../repositories/native_android_teaching_repository.dart';
import 'workflow_providers.dart';

final nativeAndroidTeachingRepositoryProvider =
    Provider<NativeAndroidTeachingRepository>(
      (ref) => NativeAndroidTeachingRepository(ref.watch(apiClientProvider)),
    );

final nativeAndroidTeachingListProvider =
    FutureProvider<List<NativeAndroidTeachingSessionSummary>>(
      (ref) =>
          ref.watch(nativeAndroidTeachingRepositoryProvider).listSessions(),
    );

final nativeAndroidTeachingSessionProvider =
    FutureProvider.family<NativeAndroidTeachingSession, int>(
      (ref, id) =>
          ref.watch(nativeAndroidTeachingRepositoryProvider).getSession(id),
    );

final nativeAndroidTeachingEventsProvider =
    FutureProvider.family<List<NativeAndroidTeachingEvent>, int>(
      (ref, sessionId) => ref
          .watch(nativeAndroidTeachingRepositoryProvider)
          .getEvents(sessionId),
    );
