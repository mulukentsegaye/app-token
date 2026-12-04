import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/services/native_tracker_service.dart';
import '../../domain/models/live_tracking_state.dart';
import 'repository_providers.dart';

final usageRefreshTickProvider =
    NotifierProvider<UsageRefreshTickNotifier, int>(
  UsageRefreshTickNotifier.new,
);

class UsageRefreshTickNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void bump() {
    state = state + 1;
  }
}

final liveTrackerProvider =
    NotifierProvider<LiveTrackerNotifier, LiveTrackingState>(
  LiveTrackerNotifier.new,
);

class LiveTrackerNotifier extends Notifier<LiveTrackingState> {
  StreamSubscription<TrackerNativeEvent>? _subscription;

  @override
  LiveTrackingState build() {
    final service = ref.watch(nativeTrackerServiceProvider);

    _subscription?.cancel();
    _subscription = service.trackerEvents.listen((event) {
      state = event.liveState;
      if (event.type == 'sessionCompleted') {
        ref.read(usageRefreshTickProvider.notifier).bump();
      }
    });

    ref.onDispose(() {
      _subscription?.cancel();
      _subscription = null;
    });

    Future.microtask(refreshSnapshot);
    return const LiveTrackingState.idle();
  }

  Future<void> refreshSnapshot() async {
    final snapshot =
        await ref.read(nativeTrackerServiceProvider).getLiveTrackingState();
    state = snapshot;
  }
}
