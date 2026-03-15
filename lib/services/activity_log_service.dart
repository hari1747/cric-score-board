import 'package:flutter/foundation.dart';
import '../main.dart';

class ActivityLogService {
  /// Fire-and-forget activity logging. Never throws, never blocks UI.
  static void log({
    required String action,
    required String entityType,
    String? entityId,
    Map<String, dynamic>? details,
  }) {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;

    // Fire-and-forget — don't await
    supabase.from('activity_logs').insert({
      'user_id': userId,
      'action': action,
      'entity_type': entityType,
      'entity_id': entityId,
      'details': details ?? {},
    }).then((_) {}).catchError((e) {
      debugPrint('ActivityLog error: $e');
    });
  }
}
