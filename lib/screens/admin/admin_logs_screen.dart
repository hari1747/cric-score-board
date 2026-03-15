import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_colors.dart';
import '../../services/admin_log_view_service.dart';

class AdminLogsScreen extends StatefulWidget {
  const AdminLogsScreen({super.key});

  @override
  State<AdminLogsScreen> createState() => _AdminLogsScreenState();
}

class _AdminLogsScreenState extends State<AdminLogsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _logService = AdminLogViewService();

  // Activity tab state
  List<Map<String, dynamic>> _activityLogs = [];
  bool _loadingActivity = true;
  String? _entityFilter;
  int _activityPage = 0;
  bool _hasMoreActivity = true;

  // Error tab state
  List<Map<String, dynamic>> _errorLogs = [];
  bool _loadingErrors = true;
  String? _errorTypeFilter;
  int _errorPage = 0;
  bool _hasMoreErrors = true;

  // Stats
  Map<String, int> _stats = {};

  // User search state
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _showSearchResults = false;
  String? _searchUserId;
  String? _searchUserName;

  final _entityTypes = ['team', 'match', 'tournament', 'county', 'umpire', 'auth', 'profile', 'account'];
  final _errorTypes = ['api_error', 'crash', 'user_report'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadStats();
    _loadActivityLogs();
    _loadErrorLogs();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchUsers(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _showSearchResults = false;
      });
      return;
    }
    try {
      final results = await _logService.searchUsers(query.trim());
      if (mounted) {
        setState(() {
          _searchResults = results;
          _showSearchResults = results.isNotEmpty;
        });
      }
    } catch (_) {}
  }

  void _selectUser(Map<String, dynamic> user) {
    setState(() {
      _searchUserId = user['id'] as String;
      _searchUserName = user['full_name'] as String? ??
          user['username'] as String? ??
          'User';
      _showSearchResults = false;
      _searchController.clear();
    });
    _loadActivityLogs();
    _loadErrorLogs();
  }

  void _clearUserFilter() {
    setState(() {
      _searchUserId = null;
      _searchUserName = null;
    });
    _loadActivityLogs();
    _loadErrorLogs();
  }

  Future<void> _loadStats() async {
    try {
      final stats = await _logService.getLogStats();
      if (mounted) setState(() => _stats = stats);
    } catch (_) {}
  }

  Future<void> _loadActivityLogs({bool loadMore = false}) async {
    if (!loadMore) {
      setState(() {
        _loadingActivity = true;
        _activityPage = 0;
      });
    }
    try {
      final logs = await _logService.getActivityLogs(
        entityType: _entityFilter,
        searchUserId: _searchUserId,
        page: _activityPage,
      );
      if (mounted) {
        setState(() {
          if (loadMore) {
            _activityLogs.addAll(logs);
          } else {
            _activityLogs = logs;
          }
          _hasMoreActivity = logs.length >= 30;
          _loadingActivity = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadingActivity = false);
    }
  }

  Future<void> _loadErrorLogs({bool loadMore = false}) async {
    if (!loadMore) {
      setState(() {
        _loadingErrors = true;
        _errorPage = 0;
      });
    }
    try {
      final logs = await _logService.getErrorLogs(
        errorType: _errorTypeFilter,
        searchUserId: _searchUserId,
        page: _errorPage,
      );
      if (mounted) {
        setState(() {
          if (loadMore) {
            _errorLogs.addAll(logs);
          } else {
            _errorLogs = logs;
          }
          _hasMoreErrors = logs.length >= 30;
          _loadingErrors = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadingErrors = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        title: const Text(
          'Admin Logs',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w900,
          ),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          tabs: const [
            Tab(text: 'Activity'),
            Tab(text: 'Errors'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Stats bar
          if (_stats.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: AppColors.cardBg,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _StatChip(
                    label: 'Activities (7d)',
                    value: '${_stats['activities_7d'] ?? 0}',
                    color: AppColors.primary,
                  ),
                  _StatChip(
                    label: 'Errors (7d)',
                    value: '${_stats['errors_7d'] ?? 0}',
                    color: AppColors.error,
                  ),
                  _StatChip(
                    label: 'Reports (7d)',
                    value: '${_stats['reports_7d'] ?? 0}',
                    color: AppColors.warning,
                  ),
                ],
              ),
            ),
          // User search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _searchController,
                  style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: 'Search user by name...',
                    hintStyle: const TextStyle(color: AppColors.textHint, fontSize: 14),
                    prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary, size: 20),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close, color: AppColors.textSecondary, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchResults = [];
                                _showSearchResults = false;
                              });
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.cardBg,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primary),
                    ),
                  ),
                  onChanged: _searchUsers,
                ),
                // Search results dropdown
                if (_showSearchResults)
                  Container(
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      color: AppColors.cardBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _searchResults.length,
                      itemBuilder: (ctx, i) {
                        final user = _searchResults[i];
                        final name = user['full_name'] as String? ?? '';
                        final username = user['username'] as String? ?? '';
                        return ListTile(
                          dense: true,
                          leading: CircleAvatar(
                            radius: 16,
                            backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                            child: Text(
                              (name.isNotEmpty ? name : username).substring(0, 1).toUpperCase(),
                              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 13),
                            ),
                          ),
                          title: Text(name, style: const TextStyle(color: AppColors.textPrimary, fontSize: 13)),
                          subtitle: username.isNotEmpty
                              ? Text('@$username', style: const TextStyle(color: AppColors.textHint, fontSize: 11))
                              : null,
                          onTap: () => _selectUser(user),
                        );
                      },
                    ),
                  ),
                // Active user filter chip
                if (_searchUserName != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: AppColors.adminColor.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppColors.adminColor.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.person, size: 14, color: AppColors.adminColor),
                          const SizedBox(width: 6),
                          Text(
                            'Showing logs for: $_searchUserName',
                            style: const TextStyle(color: AppColors.adminColor, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: _clearUserFilter,
                            child: const Icon(Icons.close, size: 14, color: AppColors.adminColor),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildActivityTab(),
                _buildErrorTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityTab() {
    return Column(
      children: [
        // Filter chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              _FilterChip(
                label: 'All',
                selected: _entityFilter == null,
                onTap: () {
                  _entityFilter = null;
                  _loadActivityLogs();
                },
              ),
              ..._entityTypes.map((type) => _FilterChip(
                    label: type,
                    selected: _entityFilter == type,
                    onTap: () {
                      _entityFilter = type;
                      _loadActivityLogs();
                    },
                  )),
            ],
          ),
        ),
        Expanded(
          child: _loadingActivity
              ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
              : _activityLogs.isEmpty
                  ? const Center(
                      child: Text('No activity logs', style: TextStyle(color: AppColors.textSecondary)))
                  : ListView.builder(
                      itemCount: _activityLogs.length + (_hasMoreActivity ? 1 : 0),
                      itemBuilder: (ctx, i) {
                        if (i == _activityLogs.length) {
                          return Center(
                            child: TextButton(
                              onPressed: () {
                                _activityPage++;
                                _loadActivityLogs(loadMore: true);
                              },
                              child: const Text('Load more', style: TextStyle(color: AppColors.primary)),
                            ),
                          );
                        }
                        return _ActivityLogTile(log: _activityLogs[i]);
                      },
                    ),
        ),
      ],
    );
  }

  Widget _buildErrorTab() {
    return Column(
      children: [
        // Filter chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              _FilterChip(
                label: 'All',
                selected: _errorTypeFilter == null,
                onTap: () {
                  _errorTypeFilter = null;
                  _loadErrorLogs();
                },
              ),
              ..._errorTypes.map((type) => _FilterChip(
                    label: type,
                    selected: _errorTypeFilter == type,
                    onTap: () {
                      _errorTypeFilter = type;
                      _loadErrorLogs();
                    },
                  )),
            ],
          ),
        ),
        Expanded(
          child: _loadingErrors
              ? const Center(child: CircularProgressIndicator(color: AppColors.primary))
              : _errorLogs.isEmpty
                  ? const Center(
                      child: Text('No error logs', style: TextStyle(color: AppColors.textSecondary)))
                  : ListView.builder(
                      itemCount: _errorLogs.length + (_hasMoreErrors ? 1 : 0),
                      itemBuilder: (ctx, i) {
                        if (i == _errorLogs.length) {
                          return Center(
                            child: TextButton(
                              onPressed: () {
                                _errorPage++;
                                _loadErrorLogs(loadMore: true);
                              },
                              child: const Text('Load more', style: TextStyle(color: AppColors.primary)),
                            ),
                          );
                        }
                        return _ErrorLogTile(log: _errorLogs[i]);
                      },
                    ),
        ),
      ],
    );
  }
}

// ── Reusable widgets ─────────────────────────────────────────────────────────

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _StatChip({required this.label, required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w900)),
        Text(label,
            style: const TextStyle(color: AppColors.textSecondary, fontSize: 11)),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: selected ? AppColors.primary : AppColors.cardBg,
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textSecondary,
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }
}

class _ActivityLogTile extends StatefulWidget {
  final Map<String, dynamic> log;
  const _ActivityLogTile({required this.log});

  @override
  State<_ActivityLogTile> createState() => _ActivityLogTileState();
}

class _ActivityLogTileState extends State<_ActivityLogTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final profile = log['profiles'] as Map<String, dynamic>?;
    final userName = profile?['full_name'] ?? profile?['username'] ?? 'Unknown';
    final action = log['action'] as String? ?? '';
    final entityType = log['entity_type'] as String? ?? '';
    final createdAt = log['created_at'] != null
        ? DateFormat('MMM d, h:mm a').format(DateTime.parse(log['created_at']).toLocal())
        : '';
    final details = log['details'] as Map<String, dynamic>? ?? {};

    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _getActionColor(action).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    action,
                    style: TextStyle(
                      color: _getActionColor(action),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    userName,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(createdAt,
                    style: const TextStyle(color: AppColors.textHint, fontSize: 10)),
              ],
            ),
            if (entityType.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '$entityType  ${log['entity_id'] ?? ''}',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (_expanded && details.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.scaffoldBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  details.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _getActionColor(String action) {
    if (action.contains('delete') || action.contains('remove')) return AppColors.error;
    if (action.contains('create') || action.contains('register')) return AppColors.success;
    if (action.contains('admin')) return AppColors.adminColor;
    if (action.contains('auth')) return AppColors.adminColor;
    return AppColors.primary;
  }
}

class _ErrorLogTile extends StatefulWidget {
  final Map<String, dynamic> log;
  const _ErrorLogTile({required this.log});

  @override
  State<_ErrorLogTile> createState() => _ErrorLogTileState();
}

class _ErrorLogTileState extends State<_ErrorLogTile> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final log = widget.log;
    final profile = log['profiles'] as Map<String, dynamic>?;
    final userName = profile?['full_name'] ?? profile?['username'] ?? 'Anonymous';
    final errorType = log['error_type'] as String? ?? '';
    final message = log['message'] as String? ?? '';
    final screen = log['screen'] as String?;
    final createdAt = log['created_at'] != null
        ? DateFormat('MMM d, h:mm a').format(DateTime.parse(log['created_at']).toLocal())
        : '';

    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _getErrorColor(errorType).withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    errorType,
                    style: TextStyle(
                      color: _getErrorColor(errorType),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    userName,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(createdAt,
                    style: const TextStyle(color: AppColors.textHint, fontSize: 10)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              message,
              style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
              maxLines: _expanded ? null : 2,
              overflow: _expanded ? null : TextOverflow.ellipsis,
            ),
            if (screen != null)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  'Screen: $screen',
                  style: const TextStyle(color: AppColors.textHint, fontSize: 10),
                ),
              ),
            if (_expanded) ...[
              if (log['stack_trace'] != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.scaffoldBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    log['stack_trace'] as String,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                      fontFamily: 'monospace',
                    ),
                    maxLines: 15,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              if (log['device_info'] != null) ...[
                const SizedBox(height: 6),
                Text(
                  'Device: ${_formatDeviceInfo(log['device_info'])}',
                  style: const TextStyle(color: AppColors.textHint, fontSize: 10),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Color _getErrorColor(String type) {
    switch (type) {
      case 'crash':
        return AppColors.error;
      case 'user_report':
        return AppColors.warning;
      case 'api_error':
        return AppColors.adminColor;
      default:
        return AppColors.textSecondary;
    }
  }

  String _formatDeviceInfo(dynamic info) {
    if (info is Map) {
      final platform = info['platform'] ?? '';
      final model = info['model'] ?? '';
      final version = info['version'] ?? '';
      return '$platform $model ($version)';
    }
    return info.toString();
  }
}
