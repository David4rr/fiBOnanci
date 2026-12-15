import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../bloc/finance/finance_bloc.dart';
import 'rupiah_input_formatter.dart';

/// Custom [NumberFormat] that non-destructively converts base IDR values
/// into the target currency using [AppCurrency.rateFor] before formatting.
class ConvertedCurrencyFormat implements NumberFormat {
  final String code;
  final String signPrefix;
  final NumberFormat _intFormat;
  final NumberFormat _decFormat;

  ConvertedCurrencyFormat({required this.code, this.signPrefix = ''})
      : _intFormat = NumberFormat.currency(locale: 'id_ID', symbol: '$signPrefix${AppCurrency.symbolFor(code)}', decimalDigits: 0),
        _decFormat = NumberFormat.currency(locale: 'id_ID', symbol: '$signPrefix${AppCurrency.symbolFor(code)}', decimalDigits: 2);

  @override
  String get currencySymbol => _intFormat.currencySymbol;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  String format(dynamic number) {
    if (number is! num) return _intFormat.format(number);
    final raw = number.toDouble();
    if (!raw.isFinite) return _intFormat.format(0);
    final converted = AppCurrency.fromBaseIdr(raw, code);
    if (!converted.isFinite) return _intFormat.format(0);
    final isWhole = (converted - converted.roundToDouble()).abs() < 0.005;
    if (code == 'IDR' || code == 'JPY' || isWhole) return _intFormat.format(converted.roundToDouble());
    return _decFormat.format(converted);
  }
}

/// Centralized currency symbol, offline exchange rate, & formatter resolver.
/// All database records remain stored in base IDR to prevent rounding drift.
class AppCurrency {
  AppCurrency._();

  static const _logName = 'fibonanci.currency';
  static const int maxResponseBytes = 128 * 1024;
  static const double maxValidRateToIdr = 1e9;
  static const Map<String, String> _symbols = {
    'IDR': 'Rp ', 'USD': r'$ ', 'EUR': '€ ', 'SGD': r'S$ ', 'MYR': 'RM ', 'JPY': '¥ ',
  };

  /// Default offline benchmark rates (1 unit of currency = X IDR).
  static const Map<String, double> defaultRatesToIdr = {
    'IDR': 1.0, 'USD': 16000.0, 'EUR': 17500.0, 'SGD': 12000.0, 'MYR': 3600.0, 'JPY': 105.0,
  };

  static final Map<String, double> _ratesToIdr = Map.of(defaultRatesToIdr);
  static final Map<String, ConvertedCurrencyFormat> _cache = {};
  static bool isLiveRate = false;

  static String _norm([String? code]) => (code ?? 'IDR').trim().toUpperCase();
  static String symbolFor([String? code]) => _symbols[_norm(code)] ?? '${_norm(code)} ';
  static double rateFor([String? code]) => _ratesToIdr[_norm(code)] ?? 1.0;

  static void setRate(String code, double idrPerUnit) {
    final c = _norm(code);
    if (c == 'IDR' || !idrPerUnit.isFinite || idrPerUnit <= 0 || idrPerUnit > maxValidRateToIdr) return;
    _ratesToIdr[c] = idrPerUnit;
    isLiveRate = false;
    _cache.clear();
  }

  static void resetRates() {
    _ratesToIdr..clear()..addAll(defaultRatesToIdr);
    isLiveRate = false;
    _cache.clear();
  }

  /// Fetches live market exchange rates against IDR; keeps cached/offline rates on error.
  static Future<bool> syncLiveRates({HttpClient? client, Duration timeout = const Duration(seconds: 4)}) async {
    final stopwatch = Stopwatch()..start();
    Duration remaining() {
      final left = timeout - stopwatch.elapsed;
      if (left <= Duration.zero) throw TimeoutException('Exchange rate sync timed out.');
      return left;
    }

    final ownsClient = client == null;
    final httpClient = client ?? (HttpClient()..connectionTimeout = timeout);
    try {
      final req = await httpClient.getUrl(Uri.https('open.er-api.com', '/v6/latest/IDR')).timeout(remaining());
      req.followRedirects = false;
      req.maxRedirects = 0;
      final res = await req.close().timeout(remaining());
      if (res.statusCode != 200) return false;

      final builder = BytesBuilder(copy: false);
      await for (final chunk in res.timeout(remaining())) {
        if (builder.length + chunk.length > maxResponseBytes) {
          throw const FormatException('Exchange rate response exceeded limit.');
        }
        builder.add(chunk);
      }
      final decoded = jsonDecode(utf8.decode(builder.takeBytes()));
      if (decoded is! Map || decoded['rates'] is! Map) return false;
      final rates = decoded['rates'] as Map;

      final staged = <String, double>{};
      for (final code in defaultRatesToIdr.keys) {
        if (code == 'IDR') continue;
        final raw = rates[code];
        if (raw is! num) continue;
        final perIdr = raw.toDouble();
        if (!perIdr.isFinite || perIdr <= 0) continue;
        final inverted = (1.0 / perIdr).roundToDouble();
        if (inverted.isFinite && inverted >= 1.0 && inverted <= maxValidRateToIdr) {
          staged[code] = inverted;
        }
      }
      if (staged.isEmpty) return false;
      _ratesToIdr.addAll(staged);
      isLiveRate = true;
      _cache.clear();
      return true;
    } on Object catch (e, st) {
      dev.log('syncLiveRates failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return false;
    } finally {
      if (ownsClient) httpClient.close(force: true);
    }
  }

  static double fromBaseIdr(double idrAmount, [String? code]) {
    final rate = rateFor(code);
    return !idrAmount.isFinite || rate <= 0 ? 0.0 : idrAmount / rate;
  }

  static double toBaseIdr(double amountInCurrency, [String? code]) =>
      !amountInCurrency.isFinite ? 0.0 : amountInCurrency * rateFor(code);

  static String formatIdrForInput(double idrAmount, [String? code]) =>
      RupiahInputFormatter.format(fromBaseIdr(idrAmount, code).roundToDouble());

  static double parseInputToIdr(String text, [String? code]) =>
      toBaseIdr(RupiahInputFormatter.parse(text), code);

  static String formatInputOf(BuildContext context, double idrAmount) =>
      formatIdrForInput(idrAmount, codeOf(context, listen: false));

  static double parseInputOf(BuildContext context, String text) =>
      parseInputToIdr(text, codeOf(context, listen: false));

  static NumberFormat forCode([String? code, String signPrefix = '']) {
    final c = _norm(code);
    return _cache.putIfAbsent('$signPrefix|$c', () => ConvertedCurrencyFormat(code: c, signPrefix: signPrefix));
  }

  static String codeOf(BuildContext context, {bool listen = true}) {
    try {
      return BlocProvider.of<FinanceBloc>(context, listen: listen).state.profile.currency;
    } on FlutterError {
      return 'IDR';
    } on AssertionError {
      return 'IDR'; // Tolerates callers reading AppCurrency.of(context) inside callbacks outside build().
    } on ProviderNotFoundException {
      return 'IDR';
    }
  }

  static String symbolOf(BuildContext context, {bool listen = true}) => symbolFor(codeOf(context, listen: listen));
  static NumberFormat of(BuildContext context, {bool listen = true, String signPrefix = ''}) =>
      forCode(codeOf(context, listen: listen), signPrefix);
  static NumberFormat read(BuildContext context, {String signPrefix = ''}) => of(context, listen: false, signPrefix: signPrefix);

  /// Formats compact values (Jt / Rb / k / M) symmetrically for positive and negative amounts.
  static String formatCompact(double idrVal, [String? code]) {
    final c = _norm(code);
    final sym = symbolFor(c);
    final val = fromBaseIdr(idrVal, c);
    if (!val.isFinite) return '${sym}0';
    final sign = val < 0 ? '-' : '';
    final abs = val.abs();
    if (c == 'IDR') {
      if (abs >= 1000000) return '$sign$sym${(abs / 1000000).toStringAsFixed(1)} Jt';
      if (abs >= 1000) return '$sign$sym${(abs / 1000).toStringAsFixed(0)} Rb';
      return '$sign$sym${abs.toStringAsFixed(0)}';
    }
    if (abs >= 1000000) return '$sign$sym${(abs / 1000000).toStringAsFixed(1)}M';
    if (abs >= 1000) return '$sign$sym${(abs / 1000).toStringAsFixed(1)}k';
    final isWhole = (abs - abs.roundToDouble()).abs() < 0.005;
    return '$sign$sym${abs.toStringAsFixed(isWhole ? 0 : 1)}';
  }
}
