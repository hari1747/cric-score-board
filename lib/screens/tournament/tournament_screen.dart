import 'package:flutter/material.dart';
import '../../services/tournament_service.dart';
import '../../services/team_service.dart';
import '../../config/app_colors.dart';

class TournamentScreen extends StatefulWidget {
  const TournamentScreen({super.key});

  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

class _TournamentScreenState extends State<TournamentScreen> with SingleTickerProviderStateMixin {
  final _service = TournamentService();
  late TabController _tabController;
  List<Map<String, dynamic>> _all = [];
  List<Map<String, dynamic>> _mine = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([_service.getAllTournaments(), _service.getMyTournaments()]);
      if (mounted) {
        setState(() {
          _all = results[0];
          _mine = results[1];
          _loading = false;
        });
      }
    } catch (e) {
      debugPrint('Tournament load error: $e');
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to load tournaments: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }
  void _showCreateDialog() {
    final nameCtrl = TextEditingController();
    final oversCtrl = TextEditingController(text: '20');
    final teamsCtrl = TextEditingController(text: '8');
    String format = 'knockout';
    bool isCreating = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.navyCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: Container(width: 40, height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)))),
              const SizedBox(height: 16),
              Text('Create Tournament', style: TextStyle(color: AppColors.textPrimary, fontSize: 18, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              _buildField(nameCtrl, 'Tournament Name *', Icons.emoji_events_outlined),
              const SizedBox(height: 12),
              _buildField(oversCtrl, 'Overs per match', Icons.sports_cricket, keyboardType: TextInputType.number),
              const SizedBox(height: 12),
              Text('Format', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 6),
              Row(
                children: ['knockout', 'league'].map((f) {
                  final sel = format == f;
                  return GestureDetector(
                    onTap: () => setS(() => format = f),
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: sel ? AppColors.primary : Colors.transparent,
                        border: Border.all(color: sel ? AppColors.primary : AppColors.border),
                      ),
                      child: Text(f == 'knockout' ? '🏆 Knockout' : '📋 League',
                          style: TextStyle(color: sel ? Colors.white : AppColors.textSecondary, fontWeight: FontWeight.w600)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              Text('Number of Teams', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              const SizedBox(height: 6),
              // Quick-select chips
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [2, 3, 4, 5, 6, 8, 10, 12, 16].map((t) {
                  final currentVal = int.tryParse(teamsCtrl.text.trim()) ?? 8;
                  final sel = currentVal == t;
                  return GestureDetector(
                    onTap: () => setS(() => teamsCtrl.text = t.toString()),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: sel ? AppColors.tournament : Colors.transparent,
                        border: Border.all(color: sel ? AppColors.tournament : AppColors.border),
                      ),
                      child: Text('$t', style: TextStyle(color: sel ? Colors.white : AppColors.textSecondary, fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              // Custom number input
              _buildField(teamsCtrl, 'Or enter custom number', Icons.group, keyboardType: TextInputType.number),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: isCreating ? null : () async {
                    if (nameCtrl.text.trim().isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please enter a tournament name'), backgroundColor: AppColors.warning),
                      );
                      return;
                    }
                    final teamCount = int.tryParse(teamsCtrl.text.trim()) ?? 8;
                    if (teamCount < 2) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('At least 2 teams are required'), backgroundColor: AppColors.warning),
                      );
                      return;
                    }
                    setS(() => isCreating = true);
                    try {
                      await _service.createTournament(
                        name: nameCtrl.text.trim(),
                        format: format,
                        overs: int.tryParse(oversCtrl.text.trim()) ?? 20,
                        maxTeams: teamCount,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      _load();
                    } catch (e) {
                      setS(() => isCreating = false);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Failed to create tournament: $e'),
                            backgroundColor: AppColors.error,
                            duration: const Duration(seconds: 4),
                          ),
                        );
                      }
                    }
                  },
                  child: isCreating
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Create Tournament', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openTournament(Map<String, dynamic> t) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => TournamentDetailScreen(tournament: t, service: _service),
    )).then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        elevation: 0.5,
        automaticallyImplyLeading: false,
        title: Text('Tournaments', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: GestureDetector(
              onTap: _showCreateDialog,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(20), color: AppColors.primary),
                child: const Row(children: [
                  Icon(Icons.add, color: Colors.white, size: 16),
                  SizedBox(width: 4),
                  Text('New', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                ]),
              ),
            ),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primary,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textHint,
          labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          tabs: const [Tab(text: 'ALL'), Tab(text: 'MY TOURNAMENTS')],
        ),
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: AppColors.primary))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildList(_all),
                _buildList(_mine),
              ],
            ),
    );
  }

  Widget _buildList(List<Map<String, dynamic>> items) {
    if (items.isEmpty) {
      return Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Text('🏆', style: TextStyle(fontSize: 48)),
          const SizedBox(height: 12),
          Text('No tournaments yet', style: TextStyle(color: AppColors.textSecondary, fontSize: 16)),
          const SizedBox(height: 8),
          Text('Tap + New to create one', style: TextStyle(color: AppColors.textHint, fontSize: 13)),
        ]),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: items.length,
        itemBuilder: (_, i) => _tournamentCard(items[i]),
      ),
    );
  }

  Widget _tournamentCard(Map<String, dynamic> t) {
    final status = t['status'] as String? ?? 'open';
    final format = t['format'] as String? ?? 'knockout';
    final Color statusColor;
    final String statusLabel;
    switch (status) {
      case 'open': statusColor = AppColors.primary; statusLabel = '🟢 Open'; break;
      case 'ongoing': statusColor = AppColors.tournament; statusLabel = '🏏 Ongoing'; break;
      default: statusColor = AppColors.textHint; statusLabel = '✅ Completed';
    }
    return GestureDetector(
      onTap: () => _openTournament(t),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: AppColors.cardBg,
          border: Border.all(color: statusColor.withValues(alpha: 0.3)),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
          ],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(t['name'] ?? '', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 16))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: statusColor.withValues(alpha: 0.15), border: Border.all(color: statusColor.withValues(alpha: 0.4))),
              child: Text(statusLabel, style: TextStyle(color: statusColor, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            _chip(format == 'knockout' ? '🏆 Knockout' : '📋 League', AppColors.primary),
            const SizedBox(width: 8),
            _chip('${t['overs'] ?? 20} overs', AppColors.tournament),
            const SizedBox(width: 8),
            _chip('${t['max_teams'] ?? 8} Teams', AppColors.textHint),
          ]),
        ]),
      ),
    );
  }

  Widget _chip(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), color: color.withValues(alpha: 0.1), border: Border.all(color: color.withValues(alpha: 0.3))),
    child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
  );

  Widget _buildField(TextEditingController ctrl, String label, IconData icon, {TextInputType? keyboardType}) {
    return Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: AppColors.scaffoldBg, border: Border.all(color: AppColors.border)),
      child: TextField(
        controller: ctrl,
        keyboardType: keyboardType,
        style: TextStyle(color: AppColors.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: AppColors.textHint, fontSize: 13),
          prefixIcon: Icon(icon, color: AppColors.textHint, size: 18),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }
}

// -- Tournament Detail Screen --
class TournamentDetailScreen extends StatefulWidget {
  final Map<String, dynamic> tournament;
  final TournamentService service;
  const TournamentDetailScreen({super.key, required this.tournament, required this.service});

  @override
  State<TournamentDetailScreen> createState() => _TournamentDetailScreenState();
}

class _TournamentDetailScreenState extends State<TournamentDetailScreen> {
  List<Map<String, dynamic>> _teams = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTeams();
  }

  Future<void> _loadTeams() async {
    setState(() => _loading = true);
    final teams = await widget.service.getTournamentTeams(widget.tournament['id']);
    if (mounted) setState(() { _teams = teams; _loading = false; });
  }

  void _showAddTeam() async {
    final teamService = TeamService();
    final allTeams = await teamService.getAllTeamsForMatch();
    if (!mounted) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.navyCard,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Add Team to Tournament', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 16)),
        ),
        Expanded(child: ListView.builder(
          itemCount: allTeams.length,
          itemBuilder: (_, i) {
            final team = allTeams[i];
            return ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                child: Text(team.name[0], style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w900)),
              ),
              title: Text(team.name, style: TextStyle(color: AppColors.textPrimary)),
              onTap: () async {
                Navigator.pop(context);
                await widget.service.joinTournament(tournamentId: widget.tournament['id'], teamId: team.id);
                _loadTeams();
              },
            );
          },
        )),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.tournament;
    final format = t['format'] as String? ?? 'knockout';
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        elevation: 0.5,
        iconTheme: IconThemeData(color: AppColors.textPrimary),
        title: Text(t['name'] ?? 'Tournament', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            icon: const Icon(Icons.group_add, color: AppColors.tournament),
            onPressed: _showAddTeam,
            tooltip: 'Add Team',
          ),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: AppColors.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                // Info card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _infoCol(format == 'knockout' ? '🏆 Knockout' : '📋 League', 'Format'),
                      _infoCol('${t['overs'] ?? 20}', 'Overs'),
                      _infoCol('${_teams.length} / ${t['max_teams'] ?? 8}', 'Teams'),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(children: [
                  Text('Registered Teams', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 16)),
                  const Spacer(),
                  GestureDetector(
                    onTap: _showAddTeam,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: AppColors.primary),
                      child: const Text('+ Add Team', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                if (_teams.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), color: AppColors.cardBg, border: Border.all(color: AppColors.border)),
                    child: Center(child: Text('No teams yet. Add teams to start!', style: TextStyle(color: AppColors.textSecondary))),
                  )
                else
                  ...List.generate(_teams.length, (i) {
                    final team = _teams[i]['team'];
                    if (team == null) return const SizedBox.shrink();
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: AppColors.cardBg,
                        border: Border.all(color: AppColors.borderLight),
                        boxShadow: [
                          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 8, offset: const Offset(0, 2)),
                        ],
                      ),
                      child: Row(children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                          child: Text((team['name'] as String)[0], style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w900)),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(team['name'] ?? '', style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700))),
                        Text('#${i + 1}', style: TextStyle(color: AppColors.textHint, fontSize: 12)),
                      ]),
                    );
                  }),
              ]),
            ),
    );
  }

  Widget _infoCol(String value, String label) => Column(children: [
    Text(value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 18)),
    const SizedBox(height: 2),
    Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 11)),
  ]);
}
