import 'package:flutter/material.dart';
import '../../../config/app_colors.dart';

class TermsOfServiceScreen extends StatelessWidget {
  const TermsOfServiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.scoringBg,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Terms of Service',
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
                const Text('📋', style: TextStyle(fontSize: 32)),
                const SizedBox(height: 10),
                const Text(
                  'CricScoreBoard — Terms of Service',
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
                  'By using CricScoreBoard, you agree to the following terms. Please read them carefully before using the app.',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 14,
                      height: 1.5),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          _section(
            '1. Acceptance of Terms',
            [
              _body(
                'By downloading, installing, or using CricScoreBoard ("the App"), you agree to be bound by these Terms of Service. If you do not agree to these terms, please do not use the App.',
              ),
            ],
          ),

          _section(
            '2. Description of Service',
            [
              _body('CricScoreBoard is a cricket scoring and team management application that provides:'),
              _bullet('Live ball-by-ball match scoring'),
              _bullet('Real-time score updates for viewers'),
              _bullet('Team creation and player management'),
              _bullet('Match history and statistics tracking'),
              _bullet('County cricket tournament management'),
              _bullet('Umpire registration and management'),
              _bullet('Player profiles with batting and bowling stats'),
            ],
          ),

          _section(
            '3. User Accounts',
            [
              _bullet('You must provide a valid email address to create an account'),
              _bullet('You are responsible for maintaining the security of your account'),
              _bullet('You must provide accurate and complete profile information'),
              _bullet('One account per person — duplicate accounts may be removed'),
              _bullet('You must be at least 13 years old to use the App'),
              _bullet('Admin privileges are granted by existing admins and must not be misused'),
            ],
          ),

          _section(
            '4. Acceptable Use',
            [
              _body('You agree NOT to:'),
              _bullet('Enter false or misleading match scores or statistics'),
              _bullet('Impersonate other players or create fake profiles'),
              _bullet('Use the App for any unlawful purpose'),
              _bullet('Attempt to gain unauthorized access to other accounts'),
              _bullet('Abuse the admin privileges to manipulate data'),
              _bullet('Upload offensive or inappropriate profile photos'),
              _bullet('Spam or harass other users through the App'),
              _bullet('Use automated tools or bots to interact with the App'),
            ],
          ),

          _section(
            '5. Match Scoring & Data',
            [
              _bullet('Scores entered are the responsibility of the scorer'),
              _bullet('Match creators can undo the last ball if an error is made'),
              _bullet('Once a match is completed, scores become part of the permanent record'),
              _bullet('Admins may delete matches that contain incorrect or spam data'),
              _bullet('Real-time score data is shared with all viewers of the match'),
              _bullet('Ball-by-ball data, innings, and statistics are stored on our servers'),
            ],
          ),

          _section(
            '6. Teams & County Cricket',
            [
              _bullet('Team creators are responsible for managing their team members'),
              _bullet('County cricket features are available to registered players'),
              _bullet('County points and rankings are calculated automatically based on match results'),
              _bullet('Tournament rules and fair play guidelines must be followed'),
              _bullet('Admins reserve the right to disqualify teams for rule violations'),
            ],
          ),

          _section(
            '7. Intellectual Property',
            [
              _body(
                'The App, including its design, code, graphics, and content, is owned by CricScoreBoard. You may not copy, modify, distribute, or reverse-engineer any part of the App.',
              ),
              const SizedBox(height: 8),
              _body(
                'User-generated content (profile photos, team logos) remains the property of the user. By uploading content, you grant us a license to display it within the App.',
              ),
            ],
          ),

          _section(
            '8. Service Availability',
            [
              _bullet('We strive to keep the App available 24/7 but do not guarantee uninterrupted service'),
              _bullet('We may perform maintenance that temporarily affects availability'),
              _bullet('Real-time scoring features depend on internet connectivity'),
              _bullet('We reserve the right to modify or discontinue features with reasonable notice'),
            ],
          ),

          _section(
            '9. Limitation of Liability',
            [
              _body(
                'CricScoreBoard is provided "as is" without warranties of any kind. We are not liable for:',
              ),
              _bullet('Loss of match data due to technical issues'),
              _bullet('Inaccurate scores entered by users'),
              _bullet('Service interruptions or downtime'),
              _bullet('Any damages arising from the use of the App'),
              const SizedBox(height: 8),
              _body(
                'Our total liability shall not exceed the amount you paid to use the App (which is currently free).',
              ),
            ],
          ),

          _section(
            '10. Account Termination',
            [
              _body('We may suspend or terminate your account if you:'),
              _bullet('Violate these Terms of Service'),
              _bullet('Enter fraudulent or spam match data'),
              _bullet('Abuse admin privileges'),
              _bullet('Engage in harassment or harmful behavior'),
              const SizedBox(height: 8),
              _body(
                'You may delete your account at any time from Profile → Settings → Delete Account.',
              ),
            ],
          ),

          _section(
            '11. Changes to Terms',
            [
              _body(
                'We may update these Terms from time to time. Continued use of the App after changes constitutes acceptance. We will update the "Last updated" date when changes are made.',
              ),
            ],
          ),

          _section(
            '12. Governing Law',
            [
              _body(
                'These terms are governed by the laws of India. Any disputes will be resolved in the courts of Hyderabad, Telangana.',
              ),
            ],
          ),

          _section(
            '13. Contact Us',
            [
              _body(
                'If you have questions about these Terms of Service, please contact us:',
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
                    _contactRow('🌐', 'Website', 'cricscoreboard.com'),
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
