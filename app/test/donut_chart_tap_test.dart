import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fibonanci_app/presentation/modals/report/category_donut_chart.dart';
import 'package:fibonanci_app/presentation/modals/report/category_donut_painter.dart';

void main() {
  testWidgets('all donut slices including small ones are accurately tappable', (tester) async {
    int? selected;
    const slices = [
      UnifiedDonutSlice(categoryId: 'c1', name: 'Makan', amount: 900000, percentage: 90, txCount: 5, isIncome: false, color: Colors.amber),
      UnifiedDonutSlice(categoryId: 'c2', name: 'Transport', amount: 70000, percentage: 7, txCount: 2, isIncome: false, color: Colors.purple),
      UnifiedDonutSlice(categoryId: 'c3', name: 'Parkir', amount: 30000, percentage: 3, txCount: 1, isIncome: false, color: Colors.cyan),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: StatefulBuilder(
              builder: (context, setState) => CategoryDonutChart(
                slices: slices,
                centerTotal: 1000000,
                centerLabel: 'Total',
                centerSublabel: '8 Transaksi',
                selectedIndex: selected,
                onSelectIndex: (idx) => setState(() => selected = idx),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final chartBox = tester.getRect(find.byKey(const Key('category_donut_chart')));
    final center = chartBox.center;
    final baseRadius = math.min(chartBox.width, chartBox.height) / 2 - 20;
    final segments = DonutRingPainter.computeSegments(slices, 1000000, baseRadius);

    for (int i = 0; i < segments.length; i++) {
      final midAngle = segments[i].startAngle + segments[i].sweepAngle / 2;
      final tapOffset = center + Offset(math.cos(midAngle) * baseRadius, math.sin(midAngle) * baseRadius);
      await tester.tapAt(tapOffset);
      await tester.pumpAndSettle();
      expect(selected, i, reason: 'Failed to select slice $i (${slices[i].name})');
    }
  });
}
