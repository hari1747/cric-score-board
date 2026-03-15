import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';
import '../../services/umpire_service.dart';

class UmpireRegistrationScreen extends StatefulWidget {
  const UmpireRegistrationScreen({super.key});

  @override
  State<UmpireRegistrationScreen> createState() => _UmpireRegistrationScreenState();
}

class _UmpireRegistrationScreenState extends State<UmpireRegistrationScreen> {
  final _service = UmpireService();
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _feeCtrl = TextEditingController();

  int _experienceYears = 0;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _cityCtrl.dispose();
    _bioCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      await _service.register(
        fullName: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        location: _cityCtrl.text.trim(),
        experienceYears: _experienceYears,
        bio: _bioCtrl.text.trim(),
        matchFee: double.tryParse(_feeCtrl.text.trim()),
      );
      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            backgroundColor: AppColors.navyCard,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Text('✅ Registered!',
                style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
            content: const Text(
              "You're now listed as an umpire!\nTeams can contact you for matches.",
              style: TextStyle(color: AppColors.textSecondary, height: 1.5),
            ),
            actions: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.adminColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('Done', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.appBarBg,
        elevation: 0,
        title: const Text('Register as Umpire',
            style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hero banner
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  gradient: LinearGradient(
                    colors: [AppColors.adminColor.withValues(alpha: 0.15), AppColors.cardBg],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  border: Border.all(color: AppColors.adminColor.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Text('👨‍⚖️', style: TextStyle(fontSize: 40)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Register as Umpire',
                              style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w900, fontSize: 18)),
                          const SizedBox(height: 4),
                          Text(
                            'Fill in your details so teams can find and contact you.',
                            style: TextStyle(color: AppColors.textHint, fontSize: 12, height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),

              _sectionLabel('PERSONAL DETAILS'),
              const SizedBox(height: 12),
              _inputField(controller: _nameCtrl, label: 'Full Name', icon: Icons.person_outline,
                  validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
              const SizedBox(height: 12),
              _inputField(controller: _phoneCtrl, label: 'Phone Number', icon: Icons.phone_outlined,
                  keyboardType: TextInputType.phone,
                  validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),
              const SizedBox(height: 12),
              _inputField(controller: _cityCtrl, label: 'City', icon: Icons.location_on_outlined,
                  validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null),

              const SizedBox(height: 24),
              _sectionLabel('EXPERIENCE'),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: AppColors.inputBg,
                  border: Border.all(color: AppColors.inputBorder),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _experienceYears,
                    isExpanded: true,
                    dropdownColor: AppColors.navyCard,
                    icon: const Icon(Icons.keyboard_arrow_down,
                        color: AppColors.textHint),
                    hint: Row(
                      children: [
                        const Icon(Icons.workspace_premium_outlined,
                            color: AppColors.textHint, size: 18),
                        const SizedBox(width: 12),
                        Text('Years of Experience',
                            style: TextStyle(
                                color: AppColors.textHint,
                                fontSize: 13)),
                      ],
                    ),
                    items: List.generate(21, (i) => i).map((yr) {
                      final label = yr == 0
                          ? 'Fresher (0 years)'
                          : yr == 20
                              ? '20+ years'
                              : yr == 1
                                  ? '1 year'
                                  : '$yr years';
                      return DropdownMenuItem<int>(
                        value: yr,
                        child: Row(
                          children: [
                            const Icon(Icons.workspace_premium_outlined,
                                color: AppColors.tournament, size: 16),
                            const SizedBox(width: 10),
                            Text(label,
                                style: const TextStyle(color: AppColors.textPrimary)),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _experienceYears = v);
                    },
                    selectedItemBuilder: (context) =>
                        List.generate(21, (i) => i).map((yr) {
                      final label = yr == 0
                          ? 'Fresher (0 years)'
                          : yr == 20
                              ? '20+ years'
                              : yr == 1
                                  ? '1 year'
                                  : '$yr years';
                      return Row(
                        children: [
                          const Icon(Icons.workspace_premium_outlined,
                              color: AppColors.textHint, size: 18),
                          const SizedBox(width: 12),
                          Text(label,
                              style: const TextStyle(color: AppColors.textPrimary)),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _inputField(controller: _bioCtrl, label: 'Bio / About yourself',
                  icon: Icons.info_outline, maxLines: 3),

              const SizedBox(height: 24),
              _sectionLabel('MATCH FEE'),
              const SizedBox(height: 12),
              _inputField(
                controller: _feeCtrl,
                label: 'Match Fee (₹)',
                icon: Icons.currency_rupee,
                keyboardType: TextInputType.number,
              ),
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: AppColors.tournament.withValues(alpha: 0.08),
                  border: Border.all(color: AppColors.tournament.withValues(alpha: 0.2)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: AppColors.tournament, size: 14),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Teams will see your match fee when booking you. Leave blank if free.',
                        style: TextStyle(color: AppColors.textHint, fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 36),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.adminColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isLoading
                      ? const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Register', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Text(text,
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700,
          color: AppColors.textHint, letterSpacing: 1.5));

  Widget _inputField({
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
          labelStyle: TextStyle(color: AppColors.textHint, fontSize: 13),
          prefixIcon: Icon(icon, color: AppColors.textHint, size: 18),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        ),
      ),
    );
  }
}
