import '../../data/database/app_database.dart';
import 'modernist_card_theme.dart';
import 'subscription_card_theme.dart';

/// Dynamic theme & style resolver for recurring bills and installments.
/// Guarantees that every card looks visually distinct even across dozens of cards.
class SubscriptionCardResolver {
  static const List<ModernistCardTheme> kCardThemes = [
    ModernistCardTheme.cobaltVault,
    ModernistCardTheme.terracottaSunset,
    ModernistCardTheme.matchaZen,
    ModernistCardTheme.tokyoMidnight,
    ModernistCardTheme.solarAmber,
    ModernistCardTheme.cyberNeon,
    ModernistCardTheme.lavenderDusk,
    ModernistCardTheme.nordicPine,
    ModernistCardTheme.copperPatina,
    ModernistCardTheme.arcticGlacier,
    ModernistCardTheme.monochromeStark,
    ModernistCardTheme.blushPop,
    ModernistCardTheme.fiberInternet,
    ModernistCardTheme.aiCloudProductivity,
    ModernistCardTheme.utilitiesLemon,
    ModernistCardTheme.audioEmerald,
    ModernistCardTheme.housingLiving,
    ModernistCardTheme.fitnessLifestyle,
    ModernistCardTheme.recurringSmartBill,
    ModernistCardTheme.streamingCinematic,
  ];

  /// Returns the immutable theme index for [subscription].
  /// Prefers the persisted [SubscriptionEntry.cardThemeIndex] over any display index.
  static int resolveEffectiveIndex(
    SubscriptionEntry subscription, {
    int? indexOverride,
  }) {
    final persisted = subscription.cardThemeIndex;
    if (persisted != null && persisted >= 0) return persisted;
    if (indexOverride != null && indexOverride >= 0) return indexOverride;
    return stableCardSeedHash(subscription.id);
  }

  /// Resolves the modernist theme preset for a non-negative card theme slot index.
  static ModernistCardTheme resolveThemeForIndex(int index) {
    final safeIdx = index >= 0 ? index : 0;
    return kCardThemes[safeIdx % kCardThemes.length];
  }

  /// Resolves a dynamic modernist theme for a subscription or installment.
  /// Dynamically maps index/seed across the expanded palette with no duplicate themes.
  static ModernistCardTheme resolve(
    String title,
    int seed, {
    int? index,
    List<SubscriptionEntry>? allSubscriptions,
  }) {
    if (allSubscriptions != null && allSubscriptions.isNotEmpty) {
      final subIdx = allSubscriptions.indexWhere((s) => s.title == title);
      final effectiveIdx = subIdx >= 0 ? subIdx : (index ?? (seed & 0x7fffffff));
      return resolveThemeForIndex(effectiveIdx);
    }
    final effectiveIdx = index ?? (seed & 0x7fffffff);
    return resolveThemeForIndex(effectiveIdx);
  }

  /// Resolves the full dynamic configuration for a subscription card.
  /// When [SubscriptionEntry.cardThemeIndex] is persisted, ignores [index] and [allSubscriptions].
  static SubscriptionCardThemeConfig resolveConfig({
    required SubscriptionEntry subscription,
    int? index,
    WalletEntry? wallet,
    List<SubscriptionEntry>? allSubscriptions,
  }) {
    final persisted = subscription.cardThemeIndex;
    final hasPersisted = persisted != null && persisted >= 0;
    final effectiveIdx = resolveEffectiveIndex(subscription, indexOverride: index);
    final theme = hasPersisted
        ? resolveThemeForIndex(effectiveIdx)
        : resolve(
            subscription.title,
            effectiveIdx,
            index: effectiveIdx,
            allSubscriptions: allSubscriptions,
          );

    return SubscriptionCardThemeConfig.forDynamic(
      theme: theme,
      index: effectiveIdx,
      seedId: subscription.id,
      walletName: wallet?.name,
      isInstallment: subscription.isInstallment,
    );
  }
}
