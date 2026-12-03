import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_providers.dart';

/// Keeps the router on the current screen while the profile is removed.
class DeletionInProgressNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final deletionInProgressProvider =
    NotifierProvider<DeletionInProgressNotifier, bool>(
      DeletionInProgressNotifier.new,
    );

/// Remembers which login still needs removing if the app closes mid-deletion.
class PendingAccountDeletionNotifier extends AsyncNotifier<String?> {
  final _preferences = SharedPreferencesAsync();

  String _key(String uid) => 'pending_account_deletion_$uid';

  @override
  Future<String?> build() async {
    final uid = ref.watch(authStateProvider).value?.uid;
    if (uid != null && await _preferences.getBool(_key(uid)) == true) {
      return uid;
    }
    return null;
  }

  Future<void> set(String uid, bool pending) async {
    if (pending) {
      await _preferences.setBool(_key(uid), true);
    } else {
      await _preferences.remove(_key(uid));
    }
    if (ref.mounted && ref.read(authStateProvider).value?.uid == uid) {
      state = AsyncData(pending ? uid : null);
    }
  }
}

final pendingAccountDeletionProvider =
    AsyncNotifierProvider<PendingAccountDeletionNotifier, String?>(
      PendingAccountDeletionNotifier.new,
    );
