import '../main.dart';

class AdminLogViewService {
  /// Fetch activity logs with optional filters. Paginated.
  Future<List<Map<String, dynamic>>> getActivityLogs({
    String? entityType,
    String? searchUserId,
    int page = 0,
    int limit = 30,
  }) async {
    var query = supabase
        .from('activity_logs')
        .select('*, profiles!user_id(full_name, username, profile_photo)');

    if (entityType != null && entityType.isNotEmpty) {
      query = query.eq('entity_type', entityType);
    }
    if (searchUserId != null && searchUserId.isNotEmpty) {
      query = query.eq('user_id', searchUserId);
    }

    final res = await query
        .order('created_at', ascending: false)
        .range(page * limit, (page + 1) * limit - 1);

    return (res as List).cast<Map<String, dynamic>>();
  }

  /// Fetch error logs with optional filters. Paginated.
  Future<List<Map<String, dynamic>>> getErrorLogs({
    String? errorType,
    String? searchUserId,
    int page = 0,
    int limit = 30,
  }) async {
    var query = supabase
        .from('error_logs')
        .select('*, profiles!user_id(full_name, username)');

    if (errorType != null && errorType.isNotEmpty) {
      query = query.eq('error_type', errorType);
    }
    if (searchUserId != null && searchUserId.isNotEmpty) {
      query = query.eq('user_id', searchUserId);
    }

    final res = await query
        .order('created_at', ascending: false)
        .range(page * limit, (page + 1) * limit - 1);

    return (res as List).cast<Map<String, dynamic>>();
  }

  /// Search users by name or username for the admin user picker.
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    final res = await supabase
        .from('profiles')
        .select('id, full_name, username, profile_photo')
        .or('full_name.ilike.%$query%,username.ilike.%$query%')
        .limit(10);
    return (res as List).cast<Map<String, dynamic>>();
  }

  /// Quick stats for the admin dashboard header.
  Future<Map<String, int>> getLogStats() async {
    final activityRes = await supabase
        .from('activity_logs')
        .select('id')
        .gte('created_at', DateTime.now().subtract(const Duration(days: 7)).toIso8601String());
    final errorRes = await supabase
        .from('error_logs')
        .select('id')
        .gte('created_at', DateTime.now().subtract(const Duration(days: 7)).toIso8601String());
    final reportsRes = await supabase
        .from('error_logs')
        .select('id')
        .eq('error_type', 'user_report')
        .gte('created_at', DateTime.now().subtract(const Duration(days: 7)).toIso8601String());

    return {
      'activities_7d': (activityRes as List).length,
      'errors_7d': (errorRes as List).length,
      'reports_7d': (reportsRes as List).length,
    };
  }
}
