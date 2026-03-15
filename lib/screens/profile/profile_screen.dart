import 'package:flutter/material.dart';
import '../../config/app_colors.dart';
import '../../main.dart';
import '../../services/account_service.dart';
import '../../services/error_log_service.dart';
import '../../services/umpire_service.dart';
import '../admin/admin_logs_screen.dart';
import '../auth/login_screen.dart';
import '../auth/profile_setup_screen.dart';
import '../settings/privacy_policy_screen.dart';
import '../settings/terms_of_service_screen.dart';
import '../umpire/umpire_hub_screen.dart';
import '../umpire/umpire_registration_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _profile;
  Map<String, dynamic>? _umpireProfile;
  Map<String, int> _playerStats = {'matches': 0, 'runs': 0, 'wickets': 0};
  bool _isLoading = true;
  bool _isDeletingAccount = false;
  bool _isAdmin = false;

  final _umpireService = UmpireService();
  final _accountService = AccountService();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _isLoading = true);
    try {
      final userId = supabase.auth.currentUser?.id;
      if (userId == null) return;

      // Launch all three concurrently, then await each
      final profileFuture =
          supabase.from('profiles').select().eq('id', userId).single();
      final umpireFuture = _umpireService.getMyProfile();
      final statsFuture = _fetchPlayerStats(userId);

      final profile = await profileFuture;
      final umpire = await umpireFuture;
      final stats = await statsFuture;

      setState(() {
        _profile = profile;
        _umpireProfile = umpire;
        _playerStats = stats;
        _isAdmin = profile['is_admin'] == true;
      });
    } catch (e) {
      debugPrint(e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Fetches real match/runs/wickets stats for [userId] from the balls table.
  Future<Map<String, int>> _fetchPlayerStats(String userId) async {
    try {
      // Single query: all balls where user batted or bowled
      final rawBalls = await supabase
          .from('balls')
          .select(
              'innings_id, runs, is_wide, is_bye, is_leg_bye, is_wicket, batsman_id, bowler_id')
          .or('batsman_id.eq.$userId,bowler_id.eq.$userId');

      final balls = (rawBalls as List).cast<Map<String, dynamic>>();

      // ── Matches ─────────────────────────────────────────────────────────
      // Get distinct match_ids from the innings those balls belong to
      final inningsIds = balls
          .map((b) => b['innings_id'] as String)
          .toSet()
          .toList();

      int matchCount = 0;
      if (inningsIds.isNotEmpty) {
        final inningsRes = await supabase
            .from('innings')
            .select('match_id')
            .inFilter('id', inningsIds);
        matchCount = (inningsRes as List)
            .map((i) => i['match_id'] as String)
            .toSet()
            .length;
      }

      // ── Runs ─────────────────────────────────────────────────────────────
      // Count only balls where this user is the batsman, excluding wides,
      // byes, and leg-byes (those don't credit the batsman).
      final totalRuns = balls
          .where((b) =>
              b['batsman_id'] == userId &&
              !(b['is_wide'] as bool? ?? false) &&
              !(b['is_bye'] as bool? ?? false) &&
              !(b['is_leg_bye'] as bool? ?? false))
          .fold<int>(0, (sum, b) => sum + (b['runs'] as int? ?? 0));

      // ── Wickets ───────────────────────────────────────────────────────────
      final totalWickets = balls
          .where((b) =>
              b['bowler_id'] == userId &&
              (b['is_wicket'] as bool? ?? false))
          .length;

      return {
        'matches': matchCount,
        'runs': totalRuns,
        'wickets': totalWickets,
      };
    } catch (e) {
      debugPrint('Stats fetch error: $e');
      return {'matches': 0, 'runs': 0, 'wickets': 0};
    }
  }

  Future<void> _signOut() async {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Text(
          'Logout',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Are you sure you want to logout?',
          style: TextStyle(color: AppColors.textSecondary.withValues(alpha: 0.8)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textHint),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await supabase.auth.signOut();
              if (mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                  (route) => false,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text(
              'Logout',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // Profile Header
        Container(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.appBarBg, AppColors.scaffoldBg],
            ),
          ),
          child: Column(
            children: [
              // Profile Photo
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.primaryDark],
                  ),
                  border: Border.all(
                    color: AppColors.primary,
                    width: 2,
                  ),
                  image: _profile?['profile_photo'] != null
                      ? DecorationImage(
                          image: NetworkImage(_profile!['profile_photo']),
                          fit: BoxFit.cover,
                        )
                      : null,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.3),
                      blurRadius: 20,
                    ),
                  ],
                ),
                child: _profile?['profile_photo'] == null
                    ? Center(
                        child: Text(
                          _profile?['full_name']?[0]?.toUpperCase() ?? '🏏',
                          style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      )
                    : null,
              ),

              const SizedBox(height: 16),

              // Name
              Text(
                _profile?['full_name'] ?? 'Player',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary,
                ),
              ),

              const SizedBox(height: 4),

              // Username
              Text(
                '@${_profile?['username'] ?? ''}',
                style: TextStyle(
                  fontSize: 14,
                  color: AppColors.primary.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w600,
                ),
              ),

              const SizedBox(height: 8),

              // Role badge
              if (_profile?['playing_role'] != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: AppColors.primary.withValues(alpha: 0.15),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _profile!['playing_role'],
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),

              const SizedBox(height: 20),

              // Stats row
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatItem(
                      'Matches', '${_playerStats['matches'] ?? 0}'),
                  _buildDivider(),
                  _buildStatItem('Runs', '${_playerStats['runs'] ?? 0}'),
                  _buildDivider(),
                  _buildStatItem(
                      'Wickets', '${_playerStats['wickets'] ?? 0}'),
                ],
              ),
            ],
          ),
        ),

        // Edit Profile Button
        Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const ProfileSetupScreen()),
              );
              _loadProfile();
            },
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.primary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.edit_outlined, color: AppColors.primary, size: 18),
                SizedBox(width: 8),
                Text(
                  'Edit Profile',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),

        // ── Umpire Status Card ──
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: _buildUmpireCard(),
        ),

        // Profile Details
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle('Personal Details'),
              const SizedBox(height: 12),
              _buildDetailCard([
                _buildDetailRow(Icons.email_outlined, 'Email',
                    supabase.auth.currentUser?.email ?? '-'),
                _buildDetailRow(Icons.phone_outlined, 'Phone',
                    _profile?['phone'] ?? '-'),
                _buildDetailRow(Icons.calendar_today_outlined, 'Date of Birth',
                    _formatDOB(_profile?['dob'])),
                _buildDetailRow(Icons.person_outlined, 'Gender',
                    _profile?['gender'] ?? '-'),
                _buildDetailRow(Icons.location_city_outlined, 'City',
                    _profile?['city'] ?? '-'),
              ]),

              const SizedBox(height: 24),

              _buildSectionTitle('Cricket Details'),
              const SizedBox(height: 12),
              _buildDetailCard([
                _buildDetailRow(Icons.sports_cricket, 'Playing Role',
                    _profile?['playing_role'] ?? '-'),
                _buildDetailRow(Icons.sports_cricket_outlined, 'Batting Style',
                    _profile?['batting_style'] ?? '-'),
                if (_profile?['bowling_style'] != null)
                  _buildDetailRow(Icons.sports_cricket_outlined,
                      'Bowling Style', _profile!['bowling_style']),
              ]),

              const SizedBox(height: 24),

              // ── Settings & Legal ──
              _buildSectionTitle('Settings & Legal'),
              const SizedBox(height: 12),
              _buildDetailCard([
                _buildTappableRow(
                  Icons.bug_report_outlined,
                  'Report an Issue',
                  _showReportIssueDialog,
                ),
                Divider(
                    height: 1,
                    color: AppColors.border.withValues(alpha: 0.4),
                    indent: 16,
                    endIndent: 16),
                if (_isAdmin) ...[
                  _buildTappableRow(
                    Icons.admin_panel_settings,
                    'Admin Logs',
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const AdminLogsScreen()),
                    ),
                  ),
                  Divider(
                      height: 1,
                      color: AppColors.border.withValues(alpha: 0.4),
                      indent: 16,
                      endIndent: 16),
                ],
                _buildTappableRow(
                  Icons.privacy_tip_outlined,
                  'Privacy Policy',
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyScreen()),
                  ),
                ),
                Divider(
                    height: 1,
                    color: AppColors.border.withValues(alpha: 0.4),
                    indent: 16,
                    endIndent: 16),
                _buildTappableRow(
                  Icons.description_outlined,
                  'Terms of Service',
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const TermsOfServiceScreen()),
                  ),
                ),
                Divider(
                    height: 1,
                    color: AppColors.border.withValues(alpha: 0.4),
                    indent: 16,
                    endIndent: 16),
                _buildTappableRow(
                  Icons.info_outline,
                  'App Version',
                  null,
                  trailing: const Text(
                    'v1.0.0',
                    style: TextStyle(
                        color: AppColors.textHint,
                        fontSize: 13),
                  ),
                ),
              ]),

              const SizedBox(height: 16),

              // Delete Account button
              SizedBox(
                width: double.infinity,
                height: 54,
                child: _isDeletingAccount
                    ? const Center(
                        child: CircularProgressIndicator(
                            color: Colors.red))
                    : OutlinedButton(
                        onPressed: _confirmDeleteAccount,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                              color: Colors.red.withValues(alpha: 0.4)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.delete_forever,
                                color: Colors.red, size: 18),
                            SizedBox(width: 8),
                            Text(
                              'Delete Account',
                              style: TextStyle(
                                  color: Colors.red,
                                  fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      ),
              ),

              const SizedBox(height: 12),

              // Logout Button
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _signOut,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.error.withValues(alpha: 0.15),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                          color: Colors.red.withValues(alpha: 0.4)),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.logout, color: Colors.red, size: 20),
                      SizedBox(width: 10),
                      Text(
                        'Logout',
                        style: TextStyle(
                          color: Colors.red,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ],
    );
  }

  // ── Report Issue ─────────────────────────────────────────────────────────
  void _showReportIssueDialog() {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyCard,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Report an Issue',
          style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Describe the issue you are facing. We will look into it.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              maxLines: 4,
              style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
              decoration: InputDecoration(
                hintText: 'What went wrong?',
                hintStyle: const TextStyle(color: AppColors.textHint),
                filled: true,
                fillColor: AppColors.inputBg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.inputBorder),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.inputBorder),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.primary),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: AppColors.textHint)),
          ),
          ElevatedButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) {
                ErrorLogService.reportIssue(
                  description: text,
                  screen: 'ProfileScreen',
                );
                Navigator.pop(context);
                ScaffoldMessenger.of(this.context).showSnackBar(
                  const SnackBar(
                    content: Text('Issue reported. Thank you!'),
                    backgroundColor: AppColors.success,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Submit', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  // ── Delete Account ────────────────────────────────────────────────────────
  Future<void> _confirmDeleteAccount() async {
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.navyCard,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Delete Account',
            style: TextStyle(
                color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                color: Colors.orange.withValues(alpha: 0.1),
                border:
                    Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.schedule, color: Colors.orange, size: 20),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '30-Day Deletion Policy',
                      style: TextStyle(
                        color: Colors.orange,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Account deletion takes 30 days to process. During this period:',
              style: TextStyle(
                  color: AppColors.textSecondary, fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 12),
            ...[
              '• Your account will be deactivated immediately',
              '• You can cancel the deletion by logging back in within 30 days',
              '• After 30 days, all your data will be permanently removed',
            ].map((t) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(t,
                      style: const TextStyle(
                          color: AppColors.textHint,
                          fontSize: 13,
                          height: 1.3)),
                )),
            const SizedBox(height: 12),
            const Text(
              'To request account deletion, please email us at:',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: AppColors.adminColor.withValues(alpha: 0.08),
              ),
              child: const Text(
                'support@cricscoreboard.com',
                style: TextStyle(
                  color: AppColors.adminColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.adminColor,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8)),
              ),
              child: const Text('I Understand',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }

  // ── Umpire Card ───────────────────────────────────────────────────────────
  Widget _buildUmpireCard() {
    if (_umpireProfile == null) {
      // Not registered — show CTA
      return GestureDetector(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => const UmpireRegistrationScreen()),
          );
          await _loadProfile();
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: Colors.indigo.withValues(alpha: 0.08),
            border: Border.all(color: Colors.indigo.withValues(alpha: 0.25)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.indigo.withValues(alpha: 0.12),
                ),
                child: const Center(
                  child: Text('👨‍⚖️', style: TextStyle(fontSize: 22)),
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Apply as Umpire',
                      style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 15),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Fill in your details so teams can find and contact you',
                      style: TextStyle(color: AppColors.textHint, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_ios,
                  color: Colors.indigo, size: 14),
            ],
          ),
        ),
      );
    }

    // Already registered — show status
    final status = _umpireProfile!['status'] as String? ?? 'pending';
    Color statusColor;
    String statusIcon;
    String statusLabel;
    String statusDesc;

    switch (status) {
      case 'approved':
        statusColor = AppColors.primary;
        statusIcon = '✅';
        statusLabel = 'Approved Umpire';
        statusDesc = 'Your umpire profile is active and visible';
        break;
      case 'rejected':
        statusColor = Colors.red;
        statusIcon = '❌';
        statusLabel = 'Application Rejected';
        statusDesc = 'Contact admin for more information';
        break;
      default:
        statusColor = Colors.orange;
        statusIcon = '⏳';
        statusLabel = 'Pending Review';
        statusDesc = 'Certificate under review — we\'ll notify you soon';
    }

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const UmpireHubScreen()),
      ),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: statusColor.withValues(alpha: 0.07),
          border: Border.all(color: statusColor.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Text(statusIcon, style: const TextStyle(fontSize: 28)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    statusLabel,
                    style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _umpireProfile!['full_name'] ?? '',
                    style: TextStyle(
                        color: statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    statusDesc,
                    style: const TextStyle(
                        color: AppColors.textHint, fontSize: 11),
                  ),
                ],
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: statusColor.withValues(alpha: 0.12),
              ),
              child: Text(
                status.toUpperCase(),
                style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                    letterSpacing: 0.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
  String _formatDOB(String? dob) {
    if (dob == null) return '-';
    try {
      final date = DateTime.parse(dob);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return '-';
    }
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w900,
            color: AppColors.textPrimary,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textHint,
          ),
        ),
      ],
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 40,
      color: AppColors.border.withValues(alpha: 0.5),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildDetailCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppColors.cardBg,
        border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary, size: 18),
          const SizedBox(width: 12),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textHint,
              fontSize: 13,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTappableRow(
    IconData icon,
    String label,
    VoidCallback? onTap, {
    Widget? trailing,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: AppColors.primary, size: 18),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            trailing ??
                (onTap != null
                    ? const Icon(Icons.arrow_forward_ios,
                        color: AppColors.textHint, size: 14)
                    : const SizedBox.shrink()),
          ],
        ),
      ),
    );
  }
}
