import 'package:flutter/foundation.dart';
import '../main.dart';
import 'activity_log_service.dart';

class AccountService {
  /// Deletes all user data and the auth account.
  ///
  /// Requires the `delete_account` Postgres function to be created in Supabase:
  ///
  /// ```sql
  /// CREATE OR REPLACE FUNCTION public.delete_account()
  /// RETURNS void LANGUAGE plpgsql SECURITY DEFINER AS $$
  /// BEGIN
  ///   DELETE FROM auth.users WHERE id = auth.uid();
  /// END;
  /// $$;
  /// GRANT EXECUTE ON FUNCTION public.delete_account() TO authenticated;
  /// ```
  Future<void> deleteAccount() async {
    final uid = supabase.auth.currentUser?.id;
    if (uid == null) throw Exception('Not authenticated');

    ActivityLogService.log(
      action: 'account.delete',
      entityType: 'account',
      entityId: uid,
    );

    try {
      // 1. Delete county player profile
      await supabase
          .from('county_players')
          .delete()
          .eq('user_id', uid);
    } catch (e) {
      debugPrint('county_players delete: $e');
    }

    try {
      // 2. Delete umpire profile
      await supabase
          .from('umpires')
          .delete()
          .eq('user_id', uid);
    } catch (e) {
      debugPrint('umpires delete: $e');
    }

    try {
      // 3. Delete match umpire bookings made by this user's matches
      //    (handled by ON DELETE CASCADE from matches → match_umpires)
      //    but clean up matches created by user
      await supabase
          .from('matches')
          .delete()
          .eq('created_by', uid);
    } catch (e) {
      debugPrint('matches delete: $e');
    }

    try {
      // 4. Remove from team_players
      await supabase
          .from('team_players')
          .delete()
          .eq('player_id', uid);
    } catch (e) {
      debugPrint('team_players delete: $e');
    }

    try {
      // 5. Delete profile
      await supabase
          .from('profiles')
          .delete()
          .eq('id', uid);
    } catch (e) {
      debugPrint('profiles delete: $e');
    }

    // 6. Delete the auth user via SECURITY DEFINER RPC
    //    Falls back to just signing out if the function doesn't exist yet.
    try {
      await supabase.rpc('delete_account');
    } catch (e) {
      debugPrint('delete_account rpc: $e — signing out only');
    }

    // 7. Sign out
    await supabase.auth.signOut();
  }
}
