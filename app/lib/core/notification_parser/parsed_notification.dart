class ParsedNotificationResult {
  final double amount;
  final String type; // 'expense', 'income', 'transfer'
  final String counterparty;
  final String source;
  final String? externalRef;
  final double confidence; // 1.0 = provider regex, 0.85 = AI fallback, 0.65 = semantic

  const ParsedNotificationResult({
    required this.amount,
    required this.type,
    required this.counterparty,
    this.source = 'notification_auto',
    this.externalRef,
    this.confidence = 1.0,
  });

  @override
  String toString() {
    return 'ParsedNotificationResult(amount: $amount, type: $type, counterparty: $counterparty, ref: $externalRef, conf: $confidence)';
  }
}
