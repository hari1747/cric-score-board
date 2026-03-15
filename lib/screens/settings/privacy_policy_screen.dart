import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.scoringBg,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Privacy Policy',
          style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 18),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: const LinearGradient(
                colors: [AppColors.scoringBg, AppColors.darkScaffoldBg],
              ),
              border: Border.all(
                  color: AppColors.adminColor.withOpacity(0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('🏏', style: TextStyle(fontSize: 32)),
                const SizedBox(height: 10),
                const Text(
                  'CricScoreBoard — Privacy Policy',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 6),
                Text(
                  'Last updated: March 2026',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.4), fontSize: 12),
                ),
                const SizedBox(height: 12),
                Text(
                  'Your privacy matters to us. This policy explains what data CricScoreBoard collects, why we collect it, and how you can control it.',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.7), fontSize: 14, height: 1.5),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          _section(
            '1. Information We Collect',
            [
              _subsection('Account Information', [
                'Email address (used for login via OTP)',
                'Full name and username',
                'Phone number (optional)',
                'Date of birth and gender (optional)',
                'City / location (optional)',
                'Profile photo (optional)',
              ]),
              _subsection('Cricket Profile', [
                'Playing role (Batsman, Bowler, All-rounder, etc.)',
                'Batting style and bowling style',
                'Match statistics (runs, wickets, matches played)',
              ]),
              _subsection('Match & Activity Data', [
                'Matches created and scores recorded',
                'Ball-by-ball scoring data',
                'County match results and points',
                'Umpire registration details (if applicable)',
              ]),
              _subsection('Technical Data', [
                'Device type (used for crash reporting)',
                'App usage patterns to improve performance',
              ]),
            ],
          ),

          _section(
            '2. How We Use Your Information',
            [
              _bullet('To create and manage your player profile'),
              _bullet('To enable live match scoring and record history'),
              _bullet('To calculate and display statistics and leaderboards'),
              _bullet('To send login OTP codes to your email address'),
              _bullet('To allow other players to find and challenge you (County mode)'),
              _bullet('To enable umpire registration and booking features'),
              _bullet('To improve app performance and fix bugs'),
              _bullet('We do NOT use your data for advertising or marketing'),
            ],
          ),

          _section(
            '3. Data Sharing',
            [
              _body(
                'We do not sell, rent, or trade your personal information to any third parties.',
              ),
              const SizedBox(height: 10),
              _body('We share data only with:'),
              _bullet('Supabase (our database provider) — stores all app data securely on their servers. See supabase.com/privacy'),
              _bullet('Google (if you use Google Sign-In) — only your email and name are accessed'),
              _bullet('Law enforcement — only if legally required'),
            ],
          ),

          _section(
            '4. Data Storage & Security',
            [
              _body('All your data is stored securely on Supabase infrastructure (hosted on AWS). We implement:'),
              _bullet('Row Level Security (RLS) — you can only access your own data'),
              _bullet('HTTPS encryption for all data in transit'),
              _bullet('Email OTP authentication — no passwords stored'),
              _bullet('Regular security reviews of database access rules'),
            ],
          ),

          _section(
            '5. Your Rights',
            [
              _body('You have the right to:'),
              _bullet('Access your data — view all information in your profile'),
              _bullet('Edit your data — update your profile at any time'),
              _bullet('Delete your account — permanently remove all your data (see below)'),
              _bullet('Export your data — contact us to request a copy'),
              _bullet('Withdraw consent — stop using the app and delete your account'),
            ],
          ),

          _section(
            '6. Account Deletion',
            [
              _body(
                'You can delete your account at any time from Profile → Settings → Delete Account. This will permanently remove:',
              ),
              _bullet('Your player profile and personal information'),
              _bullet('All match records you created'),
              _bullet('Your county player profile and points history'),
              _bullet('Your umpire registration (if applicable)'),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  color: AppColors.warning.withOpacity(0.08),
                  border: Border.all(color: AppColors.warning.withOpacity(0.2)),
                ),
                child: Text(
                  '⚠️ Account deletion is permanent and cannot be undone. Your data will be fully removed within 24 hours.',
                  style: TextStyle(
                      color: AppColors.warning.withOpacity(0.9),
                      fontSize: 13,
                      height: 1.4),
                ),
              ),
            ],
          ),

          _section(
            '7. Children\'s Privacy',
            [
              _body(
                'CricScoreBoard is not directed at children under the age of 13. We do not knowingly collect personal information from children under 13. If you believe a child has provided us with personal information, please contact us and we will delete it promptly.',
              ),
            ],
          ),

          _section(
            '8. Cookies & Local Storage',
            [
              _body('The app stores the following data locally on your device:'),
              _bullet('Login session token (to keep you signed in)'),
              _bullet('Current striker/bowler selection per innings (SharedPreferences)'),
              _body('No advertising or tracking cookies are used.'),
            ],
          ),

          _section(
            '9. Third-Party Services',
            [
              _body('CricScoreBoard uses the following third-party services:'),
              _bullet('Supabase — Database and Authentication (supabase.com)'),
              _bullet('Google Sign-In — Optional login method (policies.google.com)'),
              _body(
                'Each third-party service has its own privacy policy. We recommend reviewing them.',
              ),
            ],
          ),

          _section(
            '10. Changes to This Policy',
            [
              _body(
                'We may update this Privacy Policy from time to time. When we do, we will update the "Last updated" date above. Continued use of the app after changes constitutes acceptance of the updated policy. We recommend checking this page periodically.',
              ),
            ],
          ),

          _section(
            '11. Contact Us',
            [
              _body(
                'If you have any questions about this Privacy Policy, your data, or to request data deletion, please contact us:',
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: AppColors.scoringBg,
                  border: Border.all(
                      color: AppColors.adminColor.withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _contactRow('📧', 'Email', 'support@cricscoreboard.com'),
                    const SizedBox(height: 8),
                    _contactRow('🌐', 'Website', 'cricscoreboard.com/privacy'),
                    const SizedBox(height: 8),
                    _contactRow('⏱️', 'Response time', 'Within 48 hours'),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 32),

          // Footer
          Center(
            child: Text(
              '© 2026 CricScoreBoard. All rights reserved.',
              style: TextStyle(
                  color: Colors.white.withOpacity(0.3), fontSize: 12),
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // ── Helper widgets ─────────────────────────────────────────────────────

  Widget _section(String title, List<Widget> children) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section title bar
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
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: AppColors.scoringBg,
              border:
                  Border.all(color: Colors.white.withOpacity(0.06)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  Widget _subsection(String title, List<String> items) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
                color: AppColors.adminColor,
                fontWeight: FontWeight.w700,
                fontSize: 13),
          ),
          const SizedBox(height: 6),
          ...items.map((item) => _bullet(item)),
        ],
      ),
    );
  }

  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5, right: 8),
            child: Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.4),
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                  color: Colors.white.withOpacity(0.75),
                  fontSize: 13,
                  height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: TextStyle(
            color: Colors.white.withOpacity(0.75),
            fontSize: 13,
            height: 1.5),
      ),
    );
  }

  Widget _contactRow(String icon, String label, String value) {
    return Row(
      children: [
        Text(icon, style: const TextStyle(fontSize: 14)),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: TextStyle(
              color: Colors.white.withOpacity(0.5), fontSize: 13),
        ),
        Text(
          value,
          style: const TextStyle(
              color: AppColors.adminColor,
              fontSize: 13,
              fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
