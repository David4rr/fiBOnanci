import 'package:flutter/material.dart';
import 'modernist_card_theme.dart';

enum CardBadgeType { mastercard, jcb, gpay, amex, chip, diners }

class SubscriptionCardThemeConfig {
  final Color backgroundColor;
  final Color primaryGraphicColor;
  final Color secondaryGraphicColor;
  final Color textColor;
  final Color badgeColor;
  final String networkBadgeText;
  final CardBadgeType badgeType;

  const SubscriptionCardThemeConfig({
    required this.backgroundColor,
    required this.primaryGraphicColor,
    required this.secondaryGraphicColor,
    required this.textColor,
    required this.badgeColor,
    required this.networkBadgeText,
    required this.badgeType,
  });

  static SubscriptionCardThemeConfig forTheme(ModernistCardTheme theme) {
    switch (theme) {
      case ModernistCardTheme.streamingCinematic:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF1E1418), primaryGraphicColor: Color(0xFFE50914),
          secondaryGraphicColor: Color(0xFFFF5252), textColor: Color(0xFFFFFFFF),
          badgeColor: Color(0xFFE50914), networkBadgeText: 'PREMIUM', badgeType: CardBadgeType.mastercard,
        );
      case ModernistCardTheme.audioEmerald:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF7CB88D), primaryGraphicColor: Color(0xFF183820),
          secondaryGraphicColor: Color(0xFF67A578), textColor: Color(0xFF0F2615),
          badgeColor: Color(0xFF0F2615), networkBadgeText: 'AUDIO PASS', badgeType: CardBadgeType.chip,
        );
      case ModernistCardTheme.utilitiesLemon:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFFF3F76E), primaryGraphicColor: Color(0xFFE2E658),
          secondaryGraphicColor: Color(0xFF20221A), textColor: Color(0xFF1A1C16),
          badgeColor: Color(0xFF1A1C16), networkBadgeText: 'UTILITY', badgeType: CardBadgeType.jcb,
        );
      case ModernistCardTheme.fiberInternet:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF9EACF0), primaryGraphicColor: Color(0xFF1E2856),
          secondaryGraphicColor: Color(0xFF8697E6), textColor: Color(0xFF151C3E),
          badgeColor: Color(0xFF151C3E), networkBadgeText: 'INTERNET', badgeType: CardBadgeType.gpay,
        );
      case ModernistCardTheme.aiCloudProductivity:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFFE5E3DC), primaryGraphicColor: Color(0xFFE84E38),
          secondaryGraphicColor: Color(0xFFE84E38), textColor: Color(0xFF181A1E),
          badgeColor: Color(0xFF181A1E), networkBadgeText: 'PRO CLOUD', badgeType: CardBadgeType.mastercard,
        );
      case ModernistCardTheme.housingLiving:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF56626A), primaryGraphicColor: Color(0xFF455057),
          secondaryGraphicColor: Color(0xFF75838B), textColor: Color(0xFFFFFFFF),
          badgeColor: Color(0xFFFFFFFF), networkBadgeText: 'HOUSING', badgeType: CardBadgeType.amex,
        );
      case ModernistCardTheme.fitnessLifestyle:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFFF0715B), primaryGraphicColor: Color(0xFFE05640),
          secondaryGraphicColor: Color(0xFFF89280), textColor: Color(0xFFFFFFFF),
          badgeColor: Color(0xFFFFFFFF), networkBadgeText: 'FITNESS', badgeType: CardBadgeType.mastercard,
        );
      case ModernistCardTheme.recurringSmartBill:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFFDDD9D0), primaryGraphicColor: Color(0xFF333333),
          secondaryGraphicColor: Color(0xFF555555), textColor: Color(0xFF222222),
          badgeColor: Color(0xFF222222), networkBadgeText: 'RECURRING', badgeType: CardBadgeType.chip,
        );
      case ModernistCardTheme.tokyoMidnight:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF0D1326), primaryGraphicColor: Color(0xFF3B82F6),
          secondaryGraphicColor: Color(0xFF60A5FA), textColor: Color(0xFFE2E8F0),
          badgeColor: Color(0xFF3B82F6), networkBadgeText: 'MIDNIGHT', badgeType: CardBadgeType.jcb,
        );
      case ModernistCardTheme.solarAmber:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFFF59E0B), primaryGraphicColor: Color(0xFFB45309),
          secondaryGraphicColor: Color(0xFFFDE68A), textColor: Color(0xFF451A03),
          badgeColor: Color(0xFF78350F), networkBadgeText: 'SOLAR', badgeType: CardBadgeType.diners,
        );
      case ModernistCardTheme.arcticGlacier:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFFE0F2FE), primaryGraphicColor: Color(0xFF0284C7),
          secondaryGraphicColor: Color(0xFFBAE6FD), textColor: Color(0xFF0C4A6E),
          badgeColor: Color(0xFF0369A1), networkBadgeText: 'GLACIER', badgeType: CardBadgeType.chip,
        );
      case ModernistCardTheme.cyberNeon:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF1E1035), primaryGraphicColor: Color(0xFFEC4899),
          secondaryGraphicColor: Color(0xFF06B6D4), textColor: Color(0xFFFDF4FF),
          badgeColor: Color(0xFFEC4899), networkBadgeText: 'CYBER', badgeType: CardBadgeType.gpay,
        );
      case ModernistCardTheme.matchaZen:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFFD1E7D0), primaryGraphicColor: Color(0xFF3B6E44),
          secondaryGraphicColor: Color(0xFFA3D1A5), textColor: Color(0xFF1B3821),
          badgeColor: Color(0xFF2E5936), networkBadgeText: 'MATCHA', badgeType: CardBadgeType.chip,
        );
      case ModernistCardTheme.terracottaSunset:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF993D29), primaryGraphicColor: Color(0xFFFDBA74),
          secondaryGraphicColor: Color(0xFFEA580C), textColor: Color(0xFFFFF7ED),
          badgeColor: Color(0xFFFDBA74), networkBadgeText: 'SUNSET', badgeType: CardBadgeType.amex,
        );
      case ModernistCardTheme.monochromeStark:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF18181B), primaryGraphicColor: Color(0xFFFAFAFA),
          secondaryGraphicColor: Color(0xFF71717A), textColor: Color(0xFFFAFAFA),
          badgeColor: Color(0xFFFAFAFA), networkBadgeText: 'BAUHAUS', badgeType: CardBadgeType.chip,
        );
      case ModernistCardTheme.lavenderDusk:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFFDDD6FE), primaryGraphicColor: Color(0xFF6D28D9),
          secondaryGraphicColor: Color(0xFFC4B5FD), textColor: Color(0xFF3B0764),
          badgeColor: Color(0xFF5B21B6), networkBadgeText: 'LAVENDER', badgeType: CardBadgeType.jcb,
        );
      case ModernistCardTheme.cobaltVault:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF1D4ED8), primaryGraphicColor: Color(0xFF93C5FD),
          secondaryGraphicColor: Color(0xFF3B82F6), textColor: Color(0xFFEFF6FF),
          badgeColor: Color(0xFFDBEAFE), networkBadgeText: 'COBALT', badgeType: CardBadgeType.diners,
        );
      case ModernistCardTheme.blushPop:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFFFCE7F3), primaryGraphicColor: Color(0xFFDB2777),
          secondaryGraphicColor: Color(0xFFF472B6), textColor: Color(0xFF831843),
          badgeColor: Color(0xFFBE185D), networkBadgeText: 'BLUSH', badgeType: CardBadgeType.gpay,
        );
      case ModernistCardTheme.nordicPine:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF143026), primaryGraphicColor: Color(0xFF34D399),
          secondaryGraphicColor: Color(0xFF059669), textColor: Color(0xFFECFDF5),
          badgeColor: Color(0xFF10B981), networkBadgeText: 'NORDIC', badgeType: CardBadgeType.chip,
        );
      case ModernistCardTheme.copperPatina:
        return const SubscriptionCardThemeConfig(
          backgroundColor: Color(0xFF78350F), primaryGraphicColor: Color(0xFFF59E0B),
          secondaryGraphicColor: Color(0xFF2DD4BF), textColor: Color(0xFFFEF3C7),
          badgeColor: Color(0xFFF59E0B), networkBadgeText: 'COPPER', badgeType: CardBadgeType.amex,
        );
    }
  }

  static SubscriptionCardThemeConfig forDynamic({
    required ModernistCardTheme theme,
    required int index,
    required String seedId,
    String? walletName,
    bool isInstallment = false,
  }) {
    final safeIndex = index >= 0 ? index : 0;
    final baseConfig = forTheme(theme);
    final networkName = walletName?.toUpperCase() ?? (isInstallment ? 'CICILAN' : baseConfig.networkBadgeText);
    if (safeIndex < 20) {
      return SubscriptionCardThemeConfig(
        backgroundColor: baseConfig.backgroundColor,
        primaryGraphicColor: baseConfig.primaryGraphicColor,
        secondaryGraphicColor: baseConfig.secondaryGraphicColor,
        textColor: baseConfig.textColor,
        badgeColor: baseConfig.badgeColor,
        networkBadgeText: networkName,
        badgeType: baseConfig.badgeType,
      );
    }

    final double goldenHue = (210.0 + ((safeIndex % 3600) * 137.508) + (stableCardSeedHash(seedId) % 29)) % 360.0;
    final bool isDark = safeIndex % 2 == 0;
    final Color bg = isDark
        ? HSLColor.fromAHSL(1.0, goldenHue, 0.62, 0.16).toColor()
        : HSLColor.fromAHSL(1.0, goldenHue, 0.76, 0.78).toColor();
    final Color primaryG = isDark
        ? HSLColor.fromAHSL(1.0, (goldenHue + 35) % 360, 0.85, 0.62).toColor()
        : HSLColor.fromAHSL(1.0, (goldenHue + 45) % 360, 0.80, 0.32).toColor();
    final Color secondaryG = isDark
        ? HSLColor.fromAHSL(1.0, (goldenHue + 175) % 360, 0.70, 0.48).toColor()
        : HSLColor.fromAHSL(1.0, (goldenHue + 155) % 360, 0.65, 0.42).toColor();
    final Color txt = isDark ? Colors.white : const Color(0xFF0A0B0E);

    return SubscriptionCardThemeConfig(
      backgroundColor: bg,
      primaryGraphicColor: primaryG,
      secondaryGraphicColor: secondaryG,
      textColor: txt,
      badgeColor: txt,
      networkBadgeText: networkName,
      badgeType: CardBadgeType.values[safeIndex % CardBadgeType.values.length],
    );
  }
}
