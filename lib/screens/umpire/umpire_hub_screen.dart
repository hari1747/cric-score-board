import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../main.dart';
import '../../services/umpire_service.dart';
import 'umpire_registration_screen.dart';

class UmpireHubScreen extends StatefulWidget {
  const UmpireHubScreen({super.key});

  @override
  State<UmpireHubScreen> createState() => _UmpireHubScreenState();
}

class _UmpireHubScreenState extends State<UmpireHubScreen> {
  final _service = UmpireService();

  List<Map<String, dynamic>> _umpires = [];
  Map<String, dynamic>? _myUmpireProfile; // my umpire registration (if any)
  Map<String, dynamic>? _myUserProfile; // my user profile (for pre-fill)
  List<Map<String, dynamic>> _incomingRequests = [];
  bool _isLoading = true;
  String _filter = 'all'; // 'all' | 'approved'

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      final uid = supabase.auth.currentUser?.id;

      // Load umpire profile, all umpires, and user profile in parallel
      final umpireProfileFuture = _service.getMyProfile();
      final allUmpiresFuture = _service.getAllUmpires();
      final userProfileFuture = uid != null
          ? supabase.from('profiles').select().eq('id', uid).maybeSingle()
          : Future.value(null);

      _myUmpireProfile = await umpireProfileFuture;
      _umpires = await allUmpiresFuture;
      _myUserProfile = await userProfileFuture as Map<String, dynamic>?;

      // Load incoming requests if user is a registered umpire
      if (_myUmpireProfile != null) {
        _incomingRequests =
            await _service.getIncomingRequests(_myUmpireProfile!['id']);
      }
    } catch (e) {
      debugPrint('Umpire hub error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _filteredUmpires {
    if (_filter == 'approved') {
      return _umpires.where((u) => u['status'] == 'approved').toList();
    }
    return _umpires;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        elevation: 0,
        title: const Text(
          '👨‍⚖️  Umpires',
          style: TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        actions: [
          if (_myUmpireProfile == null)
            TextButton.icon(
              onPressed: _goRegister,
              icon: const Icon(Icons.add, color: AppColors.adminColor, size: 16),
              label: const Text('Register',
                  style: TextStyle(
                      color: AppColors.adminColor, fontWeight: FontWeight.w700)),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.adminColor))
          : RefreshIndicator(
              color: AppColors.adminColor,
              onRefresh: _load,
              child: CustomScrollView(
                slivers: [
                  // ── My umpire status card ──
                  if (_myUmpireProfile != null)
                    SliverToBoxAdapter(child: _buildMyStatusCard()),

                  // ── Incoming contact requests (only for umpires) ──
                  if (_myUmpireProfile != null && _incomingRequests.isNotEmpty)
                    SliverToBoxAdapter(
                        child: _buildIncomingRequestsSection()),

                  // ── Filter row ──
                  SliverToBoxAdapter(child: _buildFilterRow()),

                  // ── Umpire list ──
                  _filteredUmpires.isEmpty
                      ? SliverFillRemaining(child: _buildEmpty())
                      : SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (_, i) =>
                                  _buildUmpireCard(_filteredUmpires[i]),
                              childCount: _filteredUmpires.length,
                            ),
                          ),
                        ),
                ],
              ),
            ),

      // Register FAB (only if not registered)
      floatingActionButton: _myUmpireProfile == null
          ? FloatingActionButton.extended(
              onPressed: _goRegister,
              backgroundColor: AppColors.adminColor,
              icon: const Icon(Icons.person_add_outlined, color: Colors.white),
              label: const Text('Register as Umpire',
                  style: TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            )
          : null,
    );
  }

  // ── Navigation ───────────────────────────────────────────────────────
  Future<void> _goRegister() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const UmpireRegistrationScreen()),
    );
    await _load();
  }

  // ── My status card ───────────────────────────────────────────────────
  Widget _buildMyStatusCard() {
    final p = _myUmpireProfile!;
    final status = p['status'] as String? ?? 'pending';
    Color statusColor;
    String statusLabel;
    String statusIcon;

    switch (status) {
      case 'approved':
        statusColor = AppColors.adminColor;
        statusLabel = 'Approved';
        statusIcon = '✅';
        break;
      case 'rejected':
        statusColor = AppColors.error;
        statusLabel = 'Rejected';
        statusIcon = '❌';
        break;
      default:
        statusColor = AppColors.warning;
        statusLabel = 'Pending Review';
        statusIcon = '⏳';
    }

    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: statusColor.withValues(alpha: 0.08),
        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Text(statusIcon, style: const TextStyle(fontSize: 32)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'My Umpire Profile',
                  style: TextStyle(
                      color: AppColors.textHint, fontSize: 12),
                ),
                Text(
                  p['full_name'] ?? 'Unknown',
                  style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w800,
                      fontSize: 16),
                ),
                Text(
                  '${p['experience_years'] ?? 0} yrs exp · ${p['location'] ?? ''}',
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: statusColor.withValues(alpha: 0.15),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ── Incoming requests section ─────────────────────────────────────────
  Widget _buildIncomingRequestsSection() {
    final pending =
        _incomingRequests.where((r) => r['status'] == 'pending').toList();
    final others =
        _incomingRequests.where((r) => r['status'] != 'pending').toList();
    final all = [...pending, ...others];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  color: AppColors.adminColor,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                'Contact Requests',
                style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 8),
              if (pending.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: AppColors.warning.withValues(alpha: 0.2),
                  ),
                  child: Text(
                    '${pending.length} new',
                    style: const TextStyle(
                        color: AppColors.warning,
                        fontSize: 11,
                        fontWeight: FontWeight.w700),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          ...all.map((req) => _buildRequestCard(req)),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildRequestCard(Map<String, dynamic> req) {
    final status = req['status'] as String? ?? 'pending';
    final isPending = status == 'pending';
    final isAccepted = status == 'accepted';
    Color statusColor =
        isPending ? AppColors.warning : (isAccepted ? AppColors.success : AppColors.error);
    String statusLabel =
        isPending ? 'Pending' : (isAccepted ? 'Accepted' : 'Rejected');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: AppColors.cardBg,
        border: Border.all(color: statusColor.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.adminColor.withValues(alpha: 0.15),
                ),
                child: Center(
                  child: Text(
                    (req['requester_name'] as String? ?? '?')[0].toUpperCase(),
                    style: const TextStyle(
                        color: AppColors.adminColor,
                        fontWeight: FontWeight.w900,
                        fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      req['requester_name'] ?? 'Unknown',
                      style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 14),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.phone_outlined,
                            color: AppColors.adminColor, size: 12),
                        const SizedBox(width: 4),
                        Text(
                          req['requester_phone'] ?? '',
                          style: const TextStyle(
                              color: AppColors.adminColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: statusColor.withValues(alpha: 0.12),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                      color: statusColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          if ((req['message'] as String?)?.isNotEmpty == true) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: AppColors.inputBg,
              ),
              child: Text(
                '"${req['message']}"',
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 12, height: 1.4),
              ),
            ),
          ],
          if (isPending) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _respondToRequest(req['id'], 'rejected'),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    child: const Text('Decline',
                        style: TextStyle(
                            color: AppColors.error,
                            fontWeight: FontWeight.w700,
                            fontSize: 13)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _respondToRequest(req['id'], 'accepted'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.adminColor,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    child: const Text('Accept',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _respondToRequest(String requestId, String status) async {
    try {
      await _service.respondToRequest(requestId, status);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: ${e.toString()}'),
              backgroundColor: AppColors.error),
        );
      }
    }
  }

  // ── Filter row ───────────────────────────────────────────────────────
  Widget _buildFilterRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Row(
        children: [
          const Text('All Umpires',
              style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                  fontSize: 16)),
          const Spacer(),
          _filterChip('All', 'all'),
          const SizedBox(width: 8),
          _filterChip('✅ Approved', 'approved'),
        ],
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final sel = _filter == value;
    return GestureDetector(
      onTap: () => setState(() => _filter = value),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: sel
              ? AppColors.adminColor
              : AppColors.inputBg,
        ),
        child: Text(
          label,
          style: TextStyle(
              color: sel ? Colors.white : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
              fontSize: 12),
        ),
      ),
    );
  }

  // ── Umpire card ───────────────────────────────────────────────────────
  Widget _buildUmpireCard(Map<String, dynamic> u) {
    final status = u['status'] as String? ?? 'pending';
    final isMyOwnProfile = _myUmpireProfile != null &&
        _myUmpireProfile!['id'] == u['id'];

    Color statusColor = AppColors.warning;
    if (status == 'approved') statusColor = AppColors.adminColor;
    if (status == 'rejected') statusColor = AppColors.error;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: AppColors.cardBg,
        border: Border.all(
          color: status == 'approved'
              ? AppColors.adminColor.withValues(alpha: 0.15)
              : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          // Header bar — just status indicator
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
              color: statusColor.withValues(alpha: 0.07),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, color: statusColor),
                ),
                const SizedBox(width: 8),
                Text(status.toUpperCase(),
                    style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 10,
                        letterSpacing: 1)),
                const Spacer(),
                if (isMyOwnProfile)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      color: AppColors.inputBg,
                    ),
                    child: const Text('You',
                        style: TextStyle(
                            color: AppColors.textHint,
                            fontSize: 10,
                            fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          ),

          // Body
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: status == 'approved'
                        ? AppColors.adminColor.withValues(alpha: 0.15)
                        : AppColors.inputBg,
                  ),
                  child: Center(
                    child: Text(
                      (u['full_name'] as String? ?? '?')[0].toUpperCase(),
                      style: TextStyle(
                          color: status == 'approved'
                              ? AppColors.adminColor
                              : AppColors.textHint,
                          fontSize: 22,
                          fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        u['full_name'] ?? 'Unknown',
                        style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w800,
                            fontSize: 16),
                      ),
                      const SizedBox(height: 4),
                      if ((u['location'] as String?)?.isNotEmpty == true)
                        Row(children: [
                          const Icon(Icons.location_on_outlined,
                              color: AppColors.textHint, size: 13),
                          const SizedBox(width: 3),
                          Text(u['location'],
                              style: const TextStyle(
                                  color: AppColors.textSecondary, fontSize: 12)),
                        ]),
                      const SizedBox(height: 4),
                      Row(children: [
                        const Icon(Icons.workspace_premium_outlined,
                            color: AppColors.textHint, size: 13),
                        const SizedBox(width: 3),
                        Text(
                            '${u['experience_years'] ?? 0} years experience',
                            style: const TextStyle(
                                color: AppColors.textSecondary, fontSize: 12)),
                      ]),
                      if ((u['match_fee'] as num?) != null) ...[
                        const SizedBox(height: 4),
                        Row(children: [
                          const Icon(Icons.currency_rupee,
                              color: AppColors.tournament, size: 13),
                          const SizedBox(width: 3),
                          Text(
                            '₹${u['match_fee']} per match',
                            style: const TextStyle(
                                color: AppColors.tournament,
                                fontSize: 12,
                                fontWeight: FontWeight.w600),
                          ),
                        ]),
                      ],
                      if ((u['bio'] as String?)?.isNotEmpty == true) ...[
                        const SizedBox(height: 8),
                        Text(
                          u['bio'],
                          style: const TextStyle(
                              color: AppColors.textHint,
                              fontSize: 12,
                              height: 1.4),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Contact button (shown for all umpires except own profile)
          if (!isMyOwnProfile)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showContactDialog(u),
                  icon: const Icon(Icons.send_outlined,
                      size: 16, color: AppColors.adminColor),
                  label: const Text('Send Contact Request',
                      style: TextStyle(
                          color: AppColors.adminColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 13)),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                        color: AppColors.adminColor.withValues(alpha: 0.4)),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Contact request dialog ────────────────────────────────────────────
  void _showContactDialog(Map<String, dynamic> umpire) {
    final nameCtrl = TextEditingController(
        text: _myUserProfile?['full_name'] as String? ?? '');
    final phoneCtrl = TextEditingController(
        text: _myUserProfile?['phone'] as String? ?? '');
    final msgCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isSending = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.navyCard,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle bar
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2)),
                  ),
                ),

                // Title
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.adminColor.withValues(alpha: 0.15),
                      ),
                      child: Center(
                        child: Text(
                          (umpire['full_name'] as String? ?? '?')[0]
                              .toUpperCase(),
                          style: const TextStyle(
                              color: AppColors.adminColor,
                              fontWeight: FontWeight.w900,
                              fontSize: 18),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Contact Request',
                              style: TextStyle(
                                  color: AppColors.textHint,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500)),
                          Text(
                            umpire['full_name'] ?? 'Umpire',
                            style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w800,
                                fontSize: 17),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),
                const Divider(color: AppColors.border, height: 1),
                const SizedBox(height: 20),

                // Your Name
                _dialogField(
                  controller: nameCtrl,
                  label: 'Your Name',
                  icon: Icons.person_outline,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),

                // Your Phone
                _dialogField(
                  controller: phoneCtrl,
                  label: 'Your Phone Number',
                  icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),

                // Message
                _dialogField(
                  controller: msgCtrl,
                  label: 'Message (optional)',
                  icon: Icons.message_outlined,
                  maxLines: 3,
                ),

                const SizedBox(height: 20),

                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: isSending
                        ? null
                        : () async {
                            if (!formKey.currentState!.validate()) return;
                            setSheetState(() => isSending = true);
                            try {
                              await _service.sendContactRequest(
                                umpireId: umpire['id'] as String,
                                requesterName: nameCtrl.text.trim(),
                                requesterPhone: phoneCtrl.text.trim(),
                                message: msgCtrl.text.trim().isEmpty
                                    ? null
                                    : msgCtrl.text.trim(),
                              );
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        '✅ Request sent to ${umpire['full_name']}!'),
                                    backgroundColor: AppColors.adminColor,
                                  ),
                                );
                              }
                            } catch (e) {
                              setSheetState(() => isSending = false);
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                      content: Text(e.toString()),
                                      backgroundColor: AppColors.error),
                                );
                              }
                            }
                          },
                    icon: isSending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.send, color: Colors.white, size: 18),
                    label: Text(
                      isSending ? 'Sending…' : 'Send Request',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 15),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.adminColor,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dialogField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: AppColors.inputBg,
        border: Border.all(color: AppColors.inputBorder),
      ),
      child: TextFormField(
        controller: controller,
        style: const TextStyle(color: AppColors.textPrimary),
        keyboardType: keyboardType,
        maxLines: maxLines,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          labelStyle:
              TextStyle(color: AppColors.textHint, fontSize: 13),
          prefixIcon: Icon(icon, color: AppColors.textHint, size: 18),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }

  // ── Empty state ───────────────────────────────────────────────────────
  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('👨‍⚖️', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 16),
          const Text('No umpires found',
              style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          const Text(
            'Be the first to register as an umpire!',
            style: TextStyle(color: AppColors.textHint, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
