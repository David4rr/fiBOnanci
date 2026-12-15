import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../native_bridge/notification_bridge.dart';
import '../storage/atomic_json_file.dart';
import 'local_llm_model_manager.dart';

enum LlmCompatibilityTier { recommended, compatible, limited, incompatible }

class DeviceLlmSpecs {
  final String abi;
  final bool is64Bit;
  final int totalRamMb;
  final int freeStorageMb;

  const DeviceLlmSpecs({
    required this.abi,
    required this.is64Bit,
    required this.totalRamMb,
    required this.freeStorageMb,
  });

  String get ramGbLabel => '${(totalRamMb / 1024).toStringAsFixed(1)} GB';
  String get freeStorageGbLabel => '${(freeStorageMb / 1024).toStringAsFixed(1)} GB';
}

class LlmPresetRecommendation {
  final LlmCompatibilityTier tier;
  final String badgeText;
  final String reason;
  final bool enoughStorage;

  const LlmPresetRecommendation({
    required this.tier,
    required this.badgeText,
    required this.reason,
    required this.enoughStorage,
  });
}

class LlmOverallAdvice {
  final LlmCompatibilityTier tier;
  final String headline;
  final String detail;

  const LlmOverallAdvice({
    required this.tier,
    required this.headline,
    required this.detail,
  });
}

class LocalLlmCompatibility {
  static const _logName = 'fibonanci.smart_input.compat';

  @visibleForTesting
  static DeviceLlmSpecs? overrideSpecsForTest;

  @visibleForTesting
  static bool Function()? isAndroidOverride;

  static DeviceLlmSpecs? cachedSpecs;
  static DeviceLlmSpecs? get instantSpecs => overrideSpecsForTest ?? cachedSpecs;

  @visibleForTesting
  static void resetForTest() {
    overrideSpecsForTest = null;
    isAndroidOverride = null;
    cachedSpecs = null;
  }

  static Future<DeviceLlmSpecs?> fetchDeviceSpecs() async {
    if (overrideSpecsForTest != null) return overrideSpecsForTest;
    final isAndroid = isAndroidOverride?.call() ?? (!kIsWeb && Platform.isAndroid);
    if (!isAndroid || AtomicJsonFile.isDiskIoDisabled) {
      return null;
    }
    final raw = await NotificationBridge.getDeviceSpecs();
    if (raw == null) return null;
    final abi = raw['abi'];
    final is64Bit = raw['is64Bit'];
    final ram = raw['totalRamMb'];
    final storage = raw['freeStorageMb'];
    if (abi is! String ||
        abi.trim().isEmpty ||
        is64Bit is! bool ||
        ram is! num ||
        !ram.isFinite ||
        ram <= 0 ||
        storage is! num ||
        !storage.isFinite ||
        storage < 0) {
      dev.log('Rejected malformed device specs payload', name: _logName);
      return null;
    }
    final specs = DeviceLlmSpecs(
      abi: abi.trim(),
      is64Bit: is64Bit,
      totalRamMb: ram.toInt(),
      freeStorageMb: storage.toInt(),
    );
    cachedSpecs = specs;
    return specs;
  }

  static LlmPresetRecommendation evaluatePreset({
    required LocalLlmPreset preset,
    required DeviceLlmSpecs specs,
  }) {
    final enoughStorage = specs.freeStorageMb >= preset.requiredStorageMb;
    if (!specs.is64Bit) {
      return const LlmPresetRecommendation(
        tier: LlmCompatibilityTier.incompatible,
        badgeText: 'Tidak Kompatibel',
        reason: 'CPU 32-bit tidak mendukung MediaPipe LLM lokal.',
        enoughStorage: false,
      );
    }
    if (!enoughStorage) {
      return LlmPresetRecommendation(
        tier: LlmCompatibilityTier.incompatible,
        badgeText: 'Storage Penuh',
        reason: 'Butuh ruang kosong min. ${preset.requiredStorageMb} MB (tersedia ${specs.freeStorageMb} MB).',
        enoughStorage: false,
      );
    }
    if (specs.totalRamMb < 3200) {
      return LlmPresetRecommendation(
        tier: LlmCompatibilityTier.incompatible,
        badgeText: 'RAM Terlalu Kecil',
        reason: 'RAM ${specs.ramGbLabel} berisiko force-close saat memuat model.',
        enoughStorage: true,
      );
    }
    if (specs.totalRamMb < preset.minRamMb) {
      final needGb = (preset.minRamMb / 1000).ceil();
      return LlmPresetRecommendation(
        tier: LlmCompatibilityTier.limited,
        badgeText: 'Kurang Disarankan',
        reason: 'RAM ${specs.ramGbLabel} di bawah ideal ($needGb GB), bisa lambat/crash.',
        enoughStorage: true,
      );
    }
    if (preset.id == 'qwen25_05b' && specs.totalRamMb < 5500) {
      return LlmPresetRecommendation(
        tier: LlmCompatibilityTier.recommended,
        badgeText: 'Direkomendasikan',
        reason: 'Optimal untuk perangkat RAM ${specs.ramGbLabel}.',
        enoughStorage: true,
      );
    }
    if (preset.id == 'qwen25_15b' && specs.totalRamMb >= 5500) {
      return LlmPresetRecommendation(
        tier: LlmCompatibilityTier.recommended,
        badgeText: 'Direkomendasikan',
        reason: 'RAM ${specs.ramGbLabel} cukup untuk akurasi maksimal.',
        enoughStorage: true,
      );
    }
    return const LlmPresetRecommendation(
      tier: LlmCompatibilityTier.compatible,
      badgeText: 'Kompatibel',
      reason: 'Perangkat mendukung model ini.',
      enoughStorage: true,
    );
  }

  static LlmOverallAdvice evaluateDevice(DeviceLlmSpecs specs) {
    if (!specs.is64Bit || specs.totalRamMb < 3200) {
      return LlmOverallAdvice(
        tier: LlmCompatibilityTier.incompatible,
        headline: 'Tidak Disarankan untuk AI Lokal',
        detail: 'RAM ${specs.ramGbLabel} • ${specs.abi}. Gunakan Mode Gemini Cloud atau Parser Suara Offline bawaan agar tetap lancar.',
      );
    }
    if (specs.totalRamMb < 5500) {
      return LlmOverallAdvice(
        tier: LlmCompatibilityTier.recommended,
        headline: 'Cocok untuk Qwen 2.5 0.5B (Ringan)',
        detail: 'RAM ${specs.ramGbLabel} • ${specs.abi} • Sisa ${specs.freeStorageGbLabel}. Hindari 1.5B agar memori tetap aman.',
      );
    }
    return LlmOverallAdvice(
      tier: LlmCompatibilityTier.compatible,
      headline: 'Perangkat Siap untuk AI Lokal',
      detail: 'RAM ${specs.ramGbLabel} • ${specs.abi} • Sisa ${specs.freeStorageGbLabel}. Semua preset Qwen didukung.',
    );
  }
}
