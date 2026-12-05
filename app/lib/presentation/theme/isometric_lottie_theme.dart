import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

/// Dynamic Dark/Light theme color delegates for isometric Lottie animations.
class IsometricLottieTheme {
  static bool _isLight(BuildContext context) =>
      Theme.of(context).brightness == Brightness.light;

  static LottieDelegates? profileDeleteDelegates(BuildContext context) {
    if (!_isLight(context)) return null;
    return LottieDelegates(
      values: [
        ValueDelegate.color(['shredder_back', 'top_deck', '**'], value: const Color(0xFFE2E8F0)),
        ValueDelegate.strokeColor(['shredder_back', 'top_deck', '**'], value: const Color(0x240F172A)),
        ValueDelegate.color(['shredder_back', 'left_wall', '**'], value: const Color(0xFFCBD5E1)),
        ValueDelegate.color(['shredder_back', 'right_wall', '**'], value: const Color(0xFF94A3B8)),
        ValueDelegate.color(['shredder_back', 'slot_hole', '**'], value: const Color(0xFF1E293B)),
        ValueDelegate.color(['shredder_front', 'front_deck', '**'], value: const Color(0xFFE2E8F0)),
        ValueDelegate.color(['shredder_front', 'left_wall', '**'], value: const Color(0xFFCBD5E1)),
        ValueDelegate.color(['shredder_front', 'right_wall', '**'], value: const Color(0xFF94A3B8)),
        ValueDelegate.strokeColor(['shredder_front', 'front_hi', '**'], value: const Color(0x280F172A)),
        ValueDelegate.color(['profile_card', 'card_front', '**'], value: const Color(0xFFFFFFFF)),
        ValueDelegate.color(['profile_card', 'top_bevel', '**'], value: const Color(0xFFF1F5F9)),
        ValueDelegate.color(['profile_card', 'side_bevel', '**'], value: const Color(0xFFCBD5E1)),
        ValueDelegate.color(['profile_card', 'pill_1', '**'], value: const Color(0xFF334155)),
        ValueDelegate.color(['profile_card', 'pill_2', '**'], value: const Color(0xFF64748B)),
        ValueDelegate.color(['floor_shadow', 'shadow_outer', '**'], value: const Color(0x1C0F172A)),
      ],
    );
  }

  static LottieDelegates? vaultProgressDelegates(BuildContext context) {
    if (!_isLight(context)) return null;
    return LottieDelegates(
      values: [
        ValueDelegate.color(['pedestal', 'ped_0', '**'], value: const Color(0xFFE2E8F0)),
        ValueDelegate.color(['pedestal', 'ped_1', '**'], value: const Color(0xFFCBD5E1)),
        ValueDelegate.color(['pedestal', 'ped_2', '**'], value: const Color(0xFF94A3B8)),
        ValueDelegate.strokeColor(['glass_frame', '**'], value: const Color(0x55475569)),
      ],
    );
  }
}
