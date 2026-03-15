import 'package:flutter/foundation.dart';
import '../main.dart';
import 'activity_log_service.dart';
import 'error_log_service.dart';

class UmpireService {
  // ── My profile ───────────────────────────────────────────────────────
  Future<Map<String, dynamic>?> getMyProfile() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return null;
    return await supabase
        .from('umpires')
        .select()
        .eq('user_id', uid)
        .maybeSingle();
  }

  /// Count matches where this user created the match (used for auto-qualify).
  Future<int> getMyMatchCount() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) return 0;
    final res = await supabase
        .from('matches')
        .select('id')
        .eq('created_by', uid);
    return (res as List).length;
  }

  // ── Register ─────────────────────────────────────────────────────────
  Future<Map<String, dynamic>> register({
    required String fullName,
    required String phone,
    required String location,
    required int experienceYears,
    required String bio,
    double? matchFee,
  }) async {
    final uid = supabase.auth.currentUser!.id;
    final result = await supabase.from('umpires').insert({
      'user_id': uid,
      'full_name': fullName,
      'phone': phone,
      'location': location,
      'experience_years': experienceYears,
      'bio': bio,
      'match_fee': matchFee,
      'status': 'approved',
    }).select().single();
    ActivityLogService.log(
      action: 'umpire.register',
      entityType: 'umpire',
      entityId: result['id'] as String?,
      details: {'full_name': fullName, 'location': location},
    );
    return result;
  }

  // ── Browse ───────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> getApprovedUmpires() async {
    final res = await supabase
        .from('umpires')
        .select()
        .eq('status', 'approved')
        .order('experience_years', ascending: false);
    return (res as List).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> getAllUmpires() async {
    final res = await supabase
        .from('umpires')
        .select()
        .order('registered_at', ascending: false);
    return (res as List).cast<Map<String, dynamic>>();
  }

  // ── Contact Requests ─────────────────────────────────────────────────

  /// Send a contact request to an umpire.
  Future<void> sendContactRequest({
    required String umpireId,
    required String requesterName,
    required String requesterPhone,
    String? message,
  }) async {
    final uid = supabase.auth.currentUser!.id;
    await supabase.from('umpire_requests').insert({
      'umpire_id': umpireId,
      'requester_user_id': uid,
      'requester_name': requesterName,
      'requester_phone': requesterPhone,
      'message': message,
      'status': 'pending',
    });
    ActivityLogService.log(
      action: 'umpire.request',
      entityType: 'umpire',
      entityId: umpireId,
    );
  }

  /// Get all contact requests received by [umpireId] (for the umpire's view).
  Future<List<Map<String, dynamic>>> getIncomingRequests(
      String umpireId) async {
    final res = await supabase
        .from('umpire_requests')
        .select()
        .eq('umpire_id', umpireId)
        .order('created_at', ascending: false);
    return (res as List).cast<Map<String, dynamic>>();
  }

  /// Accept or reject a contact request. [status] = 'accepted' | 'rejected'.
  Future<void> respondToRequest(String requestId, String status) async {
    await supabase
        .from('umpire_requests')
        .update({'status': status}).eq('id', requestId);
  }

  // ── Booking ──────────────────────────────────────────────────────────
  Future<void> bookUmpire({
    required String matchId,
    required String umpireId,
    String role = 'main',
  }) async {
    await supabase.from('match_umpires').upsert({
      'match_id': matchId,
      'umpire_id': umpireId,
      'role': role,
    });
    ActivityLogService.log(
      action: 'umpire.book',
      entityType: 'match',
      entityId: matchId,
      details: {'umpire_id': umpireId, 'role': role},
    );
  }

  Future<void> removeUmpire({
    required String matchId,
    required String umpireId,
  }) async {
    await supabase
        .from('match_umpires')
        .delete()
        .eq('match_id', matchId)
        .eq('umpire_id', umpireId);
  }

  Future<List<Map<String, dynamic>>> getMatchUmpires(String matchId) async {
    try {
      // Fetch match_umpires rows
      final muRes = await supabase
          .from('match_umpires')
          .select('id, match_id, umpire_id, role, assigned_at')
          .eq('match_id', matchId);

      final rows = (muRes as List).cast<Map<String, dynamic>>();
      if (rows.isEmpty) return [];

      // Fetch umpire details separately (no FK join needed)
      final umpireIds = rows.map((r) => r['umpire_id'] as String).toList();
      final umpRes = await supabase
          .from('umpires')
          .select()
          .inFilter('id', umpireIds);

      final umpMap = {
        for (final u in (umpRes as List).cast<Map<String, dynamic>>())
          u['id'] as String: u
      };

      return rows
          .map((r) => {...r, 'umpire': umpMap[r['umpire_id'] as String]})
          .toList();
    } catch (e) {
      debugPrint('getMatchUmpires error: $e');
      ErrorLogService.logError(errorType: 'api_error', message: 'getMatchUmpires: $e');
      return [];
    }
  }
}
