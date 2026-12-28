import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../common/fibonanci_logo_mark.dart';

/// Bespoke monoline Phi-Vault + tilted resting ledger vector art for empty today state.
class EmptyVaultLedgerIllustration extends StatelessWidget {
  final bool isDark;
  const EmptyVaultLedgerIllustration({super.key, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final lineHi = isDark ? const Color(0xFF9098AD) : const Color(0xFF5C6558);
    final lineMid = isDark ? Colors.white.withValues(alpha: 0.18) : const Color(0xFF111317).withValues(alpha: 0.18);
    final lineLo = isDark ? Colors.white.withValues(alpha: 0.10) : const Color(0xFF111317).withValues(alpha: 0.10);
    final accent = isDark ? const Color(0xFFD4F442) : const Color(0xFF5B7E00);
    final cardBg = isDark ? const Color(0xFF13151B) : Colors.white;

    return SizedBox(
      width: 120,
      height: 116,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(120, 116),
            painter: _EmptyHaloPainter(outer: lineLo, inner: lineMid, accent: accent, tick: lineHi),
          ),
          Transform.translate(
            offset: const Offset(-4, -5),
            child: Transform.rotate(
              angle: -11 * math.pi / 180,
              child: Container(
                width: 60,
                height: 44,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: lineMid, width: 1.15),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(width: 22, height: 2.5, decoration: BoxDecoration(color: lineMid, borderRadius: BorderRadius.circular(1.2))),
                    const SizedBox(height: 6),
                    Container(width: 34, height: 2.5, decoration: BoxDecoration(color: lineLo, borderRadius: BorderRadius.circular(1.2))),
                  ],
                ),
              ),
            ),
          ),
          Transform.translate(
            offset: const Offset(3, 5),
            child: Transform.rotate(
              angle: 4 * math.pi / 180,
              child: Container(
                width: 62,
                height: 44,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: lineHi, width: 1.35),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        FibonanciLogoMark(size: 12, color: accent),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Container(
                            height: 2.4,
                            decoration: BoxDecoration(color: lineHi.withValues(alpha: 0.65), borderRadius: BorderRadius.circular(1.2)),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Container(width: 40, height: 2.2, decoration: BoxDecoration(color: lineMid, borderRadius: BorderRadius.circular(1.1))),
                    const SizedBox(height: 4),
                    Container(width: 26, height: 2.2, decoration: BoxDecoration(color: lineLo, borderRadius: BorderRadius.circular(1.1))),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHaloPainter extends CustomPainter {
  final Color outer, inner, accent, tick;
  const _EmptyHaloPainter({required this.outer, required this.inner, required this.accent, required this.tick});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final outerPaint = Paint()..color = outer..style = PaintingStyle.stroke..strokeWidth = 1.0;
    const dashCount = 34;
    const step = (math.pi * 2) / dashCount;
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: 54), i * step, step * 0.48, false, outerPaint);
    }
    canvas.drawCircle(c, 37, Paint()..color = inner..style = PaintingStyle.stroke..strokeWidth = 1.0);
    canvas.drawCircle(c + const Offset(46, -32), 3.0, Paint()..color = accent);
    canvas.drawCircle(c + const Offset(-48, 25), 2.0, Paint()..color = tick.withValues(alpha: 0.55));
    final tp = Paint()..color = tick.withValues(alpha: 0.55)..strokeWidth = 1.25..strokeCap = StrokeCap.round;
    final tCenter = c + const Offset(46, 28);
    canvas.drawLine(tCenter + const Offset(-4, 0), tCenter + const Offset(4, 0), tp);
    canvas.drawLine(tCenter + const Offset(0, -4), tCenter + const Offset(0, 4), tp);
  }

  @override
  bool shouldRepaint(covariant _EmptyHaloPainter old) =>
      old.outer != outer || old.inner != inner || old.accent != accent || old.tick != tick;
}
