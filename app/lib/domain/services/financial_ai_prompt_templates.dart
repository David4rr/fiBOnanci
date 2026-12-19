import '../../data/database/app_database.dart';
import 'financial_report_service.dart';
import 'pocket_ledger_matcher.dart';
import 'split_bill_service.dart';

/// Quick-prompt intents for Tanya AI, separating short UI chip labels
/// from concrete data-backed analytical prompts.
enum AdvisorQuickPrompt { evaluate, leaks, bills }

class FinancialAiPromptTemplates {
  static final RegExp _ctrlRx = RegExp(r'[\x00-\x1F\x7F]+');

  static String cleanLabel(String raw, {int maxChars = 36}) {
    final cleaned = raw.replaceAll(_ctrlRx, ' ').trim();
    if (cleaned.runes.length <= maxChars) return cleaned;
    return '${String.fromCharCodes(cleaned.runes.take(maxChars))}...';
  }

  static String buildQuickInstruction(
    AdvisorQuickPrompt kind, {
    String localeCode = 'id',
  }) {
    final isEn = localeCode == 'en';
    return switch ((kind, isEn)) {
      (AdvisorQuickPrompt.evaluate, true) =>
        'Evaluate my cashflow using the exact numbers in the snapshot: '
            '(1) compare Income vs Expenses, Net Cashflow, and Savings Rate; '
            '(2) compare Daily Avg Expense vs Daily Safe Allowance (over or under pace, by how much?); '
            '(3) state Operational Balance, Pending Bills, and Monthly Safe-to-Spend outlook; '
            '(4) end with 2 specific actions tied to the largest expense category or bill.',
      (AdvisorQuickPrompt.evaluate, false) =>
        'Analisis langsung arus kas periode ini dari angka nyata di ringkasan: '
            '(1) bandingkan Pemasukan vs Pengeluaran, Net Cashflow, dan Savings Rate; '
            '(2) bandingkan Rata-rata Pengeluaran Harian vs Alokasi Harian aman (boros atau aman, selisih berapa?); '
            '(3) sebutkan posisi Saldo Operasional, Tagihan Tertunda, dan Sisa Aman Bulanan; '
            '(4) tutup dengan 2 langkah spesifik mengacu pada kategori atau tagihan terbesar.',
      (AdvisorQuickPrompt.leaks, true) =>
        'Audit my spending and potential leaks from the actual figures: '
            '(1) rank the top expense categories with amount, share %, and transaction count; '
            '(2) flag high-frequency small expenses or the largest single transactions; '
            '(3) compare spending pace against my Daily Allowance; '
            '(4) name the exact category to trim and estimate savings if cut by 20%.',
      (AdvisorQuickPrompt.leaks, false) =>
        'Bedah pengeluaran dan potensi kebocoran dari data nyata di ringkasan: '
            '(1) urutkan kategori pengeluaran terbesar lengkap dengan nominal, persentase, dan jumlah transaksi; '
            '(2) sorot pengeluaran berfrekuensi tinggi atau transaksi terbesar; '
            '(3) bandingkan laju belanja terhadap Alokasi Harian; '
            '(4) sebutkan kategori spesifik yang paling realistis ditekan dan estimasi hemat jika dikurangi 20%.',
      (AdvisorQuickPrompt.bills, true) =>
        'Audit every active bill and installment listed in the snapshot: '
            '(1) list each bill by name, amount, due date, paid/unpaid status, and installment progress if any; '
            '(2) compute total bill burden vs Operational Balance and Period Income; '
            '(3) highlight the nearest upcoming unpaid bill and the heaviest fixed commitment.',
      (AdvisorQuickPrompt.bills, false) =>
        'Audit seluruh tagihan dan cicilan aktif dari daftar di ringkasan: '
            '(1) sebutkan nama, nominal, tanggal jatuh tempo, status lunas/belum, dan progres cicilan bila ada; '
            '(2) hitung beban total tagihan dibanding Saldo Operasional dan Pemasukan; '
            '(3) sorot tagihan belum lunas terdekat dan komitmen rutin paling berat.',
    };
  }

  static String formatDailyPaceLine({
    required double dailyAvg,
    required double dailySafe,
    required String Function(double) fmt,
    required bool isEn,
  }) {
    if (!dailyAvg.isFinite || !dailySafe.isFinite) return '';
    if (dailySafe <= 0) {
      return isEn
          ? 'Spending Pace: ${fmt(dailyAvg)}/day (no safe daily allowance left)'
          : 'Laju Belanja: ${fmt(dailyAvg)}/hari (alokasi harian aman sudah habis)';
    }
    final diff = dailyAvg - dailySafe;
    final pct = ((diff.abs() / dailySafe) * 100).round();
    if (diff > 0) {
      return isEn
          ? 'Spending Pace: ${fmt(dailyAvg)}/day ($pct% ABOVE safe allowance, +${fmt(diff)}/day)'
          : 'Laju Belanja: ${fmt(dailyAvg)}/hari (BOROS $pct% di atas alokasi aman, +${fmt(diff)}/hari)';
    }
    return isEn
        ? 'Spending Pace: ${fmt(dailyAvg)}/day ($pct% BELOW safe allowance, ${fmt(diff.abs())}/day margin)'
        : 'Laju Belanja: ${fmt(dailyAvg)}/hari (HEMAT $pct% di bawah alokasi aman, sisa ${fmt(diff.abs())}/hari)';
  }

  static String formatWalletFlows(
    List<WalletReportItem> breakdown,
    String Function(double) fmt,
    bool isEn,
  ) {
    final items = breakdown
        .where((w) => w.balance.isFinite && w.name.trim().isNotEmpty)
        .take(8)
        .map((w) {
          final inAmt = w.income.isFinite ? w.income : 0.0;
          final outAmt = w.expense.isFinite ? w.expense : 0.0;
          final flow = (inAmt > 0 || outAmt > 0)
              ? (isEn ? ' | in ${fmt(inAmt)}, out ${fmt(outAmt)}' : ' | masuk ${fmt(inAmt)}, keluar ${fmt(outAmt)}')
              : '';
          return '${cleanLabel(w.name, maxChars: 24)} (${fmt(w.balance)}$flow)';
        })
        .join('; ');
    return items;
  }

  static String formatBillDetails(
    List<SubscriptionEntry> subscriptions,
    DateTime now,
    String Function(double) fmt,
    bool isEn, {
    int limit = 10,
  }) {
    final active = subscriptions
        .where((s) => !s.isDeleted && s.status != 'cancelled' && s.cost.isFinite && s.cost > 0)
        .toList()
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
    if (active.isEmpty) return '';
    final months = isEn
        ? const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
        : const ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    return active.take(limit).map((s) {
      final paidLocal = s.lastPaidDate?.toLocal();
      final isPaidThisMonth = s.status == 'completed' ||
          (paidLocal != null && paidLocal.year == now.year && paidLocal.month == now.month);
      final status = isPaidThisMonth ? (isEn ? 'Paid' : 'Lunas') : (isEn ? 'Unpaid' : 'Belum');
      final due = '${s.nextDueDate.day} ${months[(s.nextDueDate.month - 1).clamp(0, 11)]}';
      final inst = s.isInstallment && s.totalCycles != null ? ' [${s.paidCycles}/${s.totalCycles}]' : '';
      return '${cleanLabel(s.title, maxChars: 26)} ${fmt(s.cost)}$inst ($due, $status)';
    }).join('; ');
  }

  static String formatTopTransactions(
    List<TransactionEntry> transactions,
    List<CategoryEntry> categories,
    List<ReceivableEntry> receivables,
    String Function(double) fmt,
    bool isEn, {
    int limit = 5,
  }) {
    final catMap = {for (final c in categories) c.id: c.name};
    final recTotals = SplitBillService.totalsByTransaction(receivables);
    final items = <({DateTime date, String label, double amt})>[];
    for (final tx in transactions) {
      if (tx.isDeleted || tx.type != 'expense' || !tx.amount.isFinite || tx.amount <= 0) continue;
      if (PocketLedgerMatcher.isPocketRef(tx.externalRef) || SplitBillService.isReimbursementTransaction(tx)) continue;
      final eff = SplitBillService.effectiveExpenseAmount(tx, recTotals);
      if (eff <= 0) continue;
      final catName = catMap[tx.categoryId] ?? (isEn ? 'Other' : 'Lainnya');
      final rawNote = (tx.notes ?? '').trim();
      final label = rawNote.isNotEmpty ? cleanLabel(rawNote, maxChars: 24) : cleanLabel(catName, maxChars: 20);
      items.add((date: tx.transactionDate.toLocal(), label: label, amt: eff));
    }
    if (items.isEmpty) return '';
    items.sort((a, b) => b.amt.compareTo(a.amt));
    return items.take(limit).map((e) => '${e.date.day}/${e.date.month} ${e.label} (${fmt(e.amt)})').join('; ');
  }

  static String formatPocketDetails(
    List<PocketEntry> pockets,
    String Function(double) fmt,
  ) {
    return pockets
        .where((p) => !p.isDeleted && p.currentAmount.isFinite && p.currentAmount >= 0)
        .take(5)
        .map((p) {
          final target = (p.targetAmount != null && p.targetAmount!.isFinite && p.targetAmount! > 0)
              ? '/${fmt(p.targetAmount!)}'
              : '';
          return '${cleanLabel(p.name, maxChars: 22)} (${fmt(p.currentAmount)}$target)';
        })
        .join('; ');
  }
}
