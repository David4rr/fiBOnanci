/// Immutable catalog metadata for a supported Indonesian financial provider.
class NotificationProviderSpec {
  final List<String> packageTokens;
  final List<String> walletTokens;
  final String label;
  final bool isBank;
  final bool useGenericBankParser;

  const NotificationProviderSpec({
    required this.packageTokens,
    required this.walletTokens,
    required this.label,
    required this.isBank,
    this.useGenericBankParser = false,
  });
}

/// Single source of truth linking provider package tokens, wallet matching cues,
/// bank vs e-wallet classification, and generic bank parser routing.
class NotificationProviderCatalog {
  NotificationProviderCatalog._();

  static final RegExp _briBoundaryRx = RegExp(r'(^|[._])bri([._]|$)');
  static final RegExp _bniBoundaryRx = RegExp(r'(^|[._])bni([._]|$)');
  static final RegExp _bluBoundaryRx = RegExp(r'(^|[._])blu([._]|$)');

  static const List<NotificationProviderSpec> entries = [
    NotificationProviderSpec(packageTokens: ['seabank', 'bke', 'digitalbank', 'sea.bank'], walletTokens: ['seabank', 'sea bank'], label: 'SeaBank', isBank: true),
    NotificationProviderSpec(packageTokens: ['bcadigital', 'blu'], walletTokens: ['blu'], label: 'blu', isBank: true),
    NotificationProviderSpec(packageTokens: ['mybca'], walletTokens: ['mybca', 'bca'], label: 'myBCA', isBank: true),
    NotificationProviderSpec(packageTokens: ['bca'], walletTokens: ['bca'], label: 'BCA', isBank: true),
    NotificationProviderSpec(packageTokens: ['mandiri', 'livin'], walletTokens: ['mandiri', 'livin'], label: 'Mandiri', isBank: true),
    NotificationProviderSpec(packageTokens: ['jago'], walletTokens: ['jago'], label: 'Bank Jago', isBank: true),
    NotificationProviderSpec(packageTokens: ['brimo', 'bri'], walletTokens: ['bri', 'brimo'], label: 'BRI', isBank: true),
    NotificationProviderSpec(packageTokens: ['wondr', 'bni'], walletTokens: ['bni', 'wondr'], label: 'BNI', isBank: true),
    NotificationProviderSpec(packageTokens: ['bsi', 'byond', 'bsm'], walletTokens: ['bsi', 'byond'], label: 'BSI', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['cimb', 'octo'], walletTokens: ['cimb', 'octo'], label: 'CIMB Niaga', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['permata'], walletTokens: ['permata'], label: 'Permata', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['danamon', 'dbank'], walletTokens: ['danamon', 'd-bank', 'dbank'], label: 'Danamon', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['jenius', 'btpn'], walletTokens: ['jenius', 'btpn'], label: 'Jenius', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['bankneo', 'neobank', 'bnc'], walletTokens: ['neo', 'bnc'], label: 'Neobank', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['superbank', 'bankfama'], walletTokens: ['superbank'], label: 'Superbank', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['krom'], walletTokens: ['krom'], label: 'Krom Bank', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['allo'], walletTokens: ['allo'], label: 'Allo Bank', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['linebank'], walletTokens: ['line'], label: 'Line Bank', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['banksaqu'], walletTokens: ['saqu'], label: 'Bank Saqu', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['flip'], walletTokens: ['flip'], label: 'Flip', isBank: true, useGenericBankParser: true),
    NotificationProviderSpec(packageTokens: ['ovo'], walletTokens: ['ovo'], label: 'OVO', isBank: false),
    NotificationProviderSpec(packageTokens: ['dana'], walletTokens: ['dana'], label: 'DANA', isBank: false),
    NotificationProviderSpec(packageTokens: ['gojek', 'gopay'], walletTokens: ['gopay', 'gojek'], label: 'GoPay', isBank: false),
    NotificationProviderSpec(packageTokens: ['shopee'], walletTokens: ['shopee'], label: 'ShopeePay', isBank: false),
    NotificationProviderSpec(packageTokens: ['mwallet', 'linkaja'], walletTokens: ['linkaja'], label: 'LinkAja', isBank: false),
  ];

  static bool pkgHasToken(String lowPkg, String token) => switch (token) {
        'bri' => lowPkg == 'bri' || _briBoundaryRx.hasMatch(lowPkg),
        'bni' => lowPkg == 'bni' || _bniBoundaryRx.hasMatch(lowPkg),
        'blu' => lowPkg == 'blu' || _bluBoundaryRx.hasMatch(lowPkg),
        _ => lowPkg.contains(token),
      };

  static NotificationProviderSpec? findByPackage(String pkg) {
    final lowPkg = pkg.toLowerCase();
    for (final entry in entries) {
      if (entry.packageTokens.any((t) => pkgHasToken(lowPkg, t))) return entry;
    }
    return null;
  }

  static bool isBankProvider(String pkg) => findByPackage(pkg)?.isBank == true;
}
