import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/food_listing.dart';

class CampusPreferenceService {
  CampusPreferenceService._();

  static final ValueNotifier<String> notifier =
  ValueNotifier<String>(Campus.induk);

  static StreamSubscription<AuthState>? _authSub;

  static String fromHub(String? hub) =>
      (hub != null && hub.toLowerCase().contains('teknologi'))
          ? Campus.teknologi
          : Campus.induk;

  static void start() {
    stop();
    final auth = Supabase.instance.client.auth;

    final hub = auth.currentUser?.userMetadata?['campus_hub'];
    notifier.value = fromHub(hub is String ? hub : null);

    _authSub = auth.onAuthStateChange.listen((state) {
      final updated = state.session?.user.userMetadata?['campus_hub'];
      if (updated is String) notifier.value = fromHub(updated);
    });
  }

  static void stop() {
    _authSub?.cancel();
    _authSub = null;
  }
}