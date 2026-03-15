import 'package:flutter/material.dart';

class AppColors {
  // Primary
  static const Color primary = Color(0xFFF5A623);       // Orange/Amber
  static const Color primaryDark = Color(0xFFE8961C);
  static const Color accent = Color(0xFFFF9800);

  // Backgrounds (dark navy theme)
  static const Color scaffoldBg = Color(0xFF0A1628);     // Dark navy scaffold
  static const Color cardBg = Color(0xFF0F1F3D);         // Navy card bg
  static const Color appBarBg = Color(0xFF0B1A3B);       // Navy appBar
  static const Color bottomNavBg = Color(0xFF0B1A3B);    // Navy bottom nav

  // Match card
  static const Color matchCardBg = Color(0xFFF5A623);   // Orange card
  static const Color matchCardText = Colors.white;

  // Text (for dark backgrounds)
  static const Color textPrimary = Color(0xFFEEEEEE);
  static const Color textSecondary = Color(0xFFAABBCC);
  static const Color textHint = Color(0xFF6B7A8D);

  // Borders (dark theme)
  static const Color border = Color(0xFF1E3050);
  static const Color borderLight = Color(0xFF162A4A);

  // Status
  static const Color live = Color(0xFFE53935);
  static const Color upcoming = Color(0xFFF5A623);
  static const Color completed = Color(0xFF43A047);

  // Misc
  static const Color four = Color(0xFF1565C0);
  static const Color six = Color(0xFFD4AF37);
  static const Color wicket = Color(0xFFE53935);

  // Aliases for common semantic uses
  static const Color error = Color(0xFFE53935);      // same as live/wicket
  static const Color success = Color(0xFF43A047);    // same as completed
  static const Color adminColor = Color(0xFF1565C0); // blue for admin badge
  static const Color warning = Color(0xFFFF9800);    // orange warning

  // Feature colors
  static const Color county = Color(0xFF2E7D32);       // dark green for county
  static const Color tournament = Color(0xFFD4AF37);   // gold for tournament (same as six)

  // Scoring / Live screen
  static const Color scoringBg = Color(0xFF0D1B35);    // dark navy for scoring screens
  static const Color wagonWheelFour = Color(0xFF00C853);   // bright green for 4s
  static const Color wagonWheelSix = Color(0xFFFFD600);    // yellow for 6s
  static const Color wagonWheelExtra = Color(0xFFFFAB00);  // amber for wides/no-balls
  static const Color wagonWheelWicket = Color(0xFFFF1744); // bright red for wickets

  // Chart colors
  static const Color chartInn1 = Color(0xFF4CAF50);   // green for innings 1
  static const Color chartInn2 = Color(0xFF2196F3);   // blue for innings 2

  // Player role colors
  static const Color allRounderColor = Color(0xFF8E24AA); // purple for all-rounders
  static const Color bowlerColor = Color(0xFFFF6D00);     // deep orange for bowlers
  static const Color adminColorDark = Color(0xFF0D47A1);  // darker blue variant

  // Dark backgrounds / gradients
  static const Color darkScaffoldBg = Color(0xFF040D1F);      // very dark navy
  static const Color navyCard = Color(0xFF0B1A3B);            // navy card bg
  static const Color navyCardLight = Color(0xFF132952);       // lighter navy
  static const Color gradientNavyDark = Color(0xFF162A4A);    // gradient variant
  static const Color countyDark = Color(0xFF1B5E20);          // dark green for county
  static const Color adminGradientDark = Color(0xFF0A3880);   // darker admin blue

  // Badge / rank colors
  static const Color tealAccent = Color(0xFF009688);          // teal for badges
  static const Color cyanBadge = Color(0xFF00BCD4);           // diamond badge
  static const Color silverBadge = Color(0xFF90A4AE);         // silver badge
  static const Color bronzeBadge = Color(0xFFCD7F32);         // bronze badge
  static const Color goldBadge = Color(0xFFFFD700);           // gold badge

  // Scoring button shadows & borders
  static const Color neonGreen = Color(0xFF00E676);           // bright green accent
  static const Color neutralDot = Color(0xFF4A5568);          // neutral gray dot
  static const Color dotGray = Color(0xFF9E9E9E);             // gray for dot balls
  static const Color pitchBrown = Color(0xFFD4A76A);          // cricket pitch color
  static const Color wagonWheelPurple = Color(0xFF9C27B0);    // purple for 4s wagon wheel
  static const Color buttonBlueBorder = Color(0xFF1E3A6E);    // dark blue border
  static const Color buttonShadowDark = Color(0xFF061029);    // very dark shadow
  static const Color buttonGreenShadow = Color(0xFF006B2A);   // green shadow
  static const Color buttonGoldenBorder = Color(0xFFFFEA00);  // golden yellow border
  static const Color buttonGoldenShadow = Color(0xFF9E8600);  // dark golden shadow
  static const Color buttonRedBorder = Color(0xFFFF5252);     // bright red border
  static const Color buttonRedShadow = Color(0xFF8B0000);     // dark red shadow

  // Orange / gold variants
  static const Color orangeDark = Color(0xFFD4920A);          // dark orange
  static const Color goldHighlight = Color(0xFFE8C547);       // gold highlight
  static const Color tournamentDark = Color(0xFFB8860B);      // dark goldenrod
  static const Color coinDeepOrange = Color(0xFFFF8F00);      // deep orange for coin

  // Coin toss colors
  static const Color coinGold = Color(0xFFFFD54F);            // golden yellow
  static const Color coinAmber = Color(0xFFFFA000);           // amber
  static const Color coinBrown = Color(0xFF5D4037);           // brown text
  static const Color coinFlipBg = Color(0xFF132952);           // navy coin flip bg

  // Input / form colors
  static const Color inputBg = Color(0xFF132952);              // navy input bg
  static const Color inputBorder = Color(0xFF1E3A6E);          // navy input border

  // Ball type colors
  static const Color ballTennis = Color(0xFF66BB6A);          // tennis ball green
  static const Color ballLeather = Color(0xFFC62828);         // leather ball red
  static const Color ballOther = Color(0xFFFFA726);           // other ball orange

  // Ball history / chart colors
  static const Color ballHistoryWicket = Color(0xFFD32F2F);   // red for wickets
  static const Color ballHistorySix = Color(0xFF7B1FA2);      // purple for 6s
  static const Color ballHistoryFour = Color(0xFF388E3C);     // green for 4s
  static const Color ballHistoryExtras = Color(0xFF795548);   // brown for extras
  static const Color ballHistoryOther = Color(0xFF1976D2);    // blue for other runs
  static const Color winGreen = Color(0xFF66BB6A);            // green for win text
}
