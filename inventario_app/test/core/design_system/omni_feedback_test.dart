import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inventario_app/core/design_system/design_system.dart';

void main() {
  testWidgets('showOmni es flotante y deja margen inferior', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(
      MaterialApp(
        theme: OmniTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (c) {
              ctx = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    ScaffoldMessenger.of(ctx).showOmni('Hecho', tone: OmniTone.success);
    await tester.pump();

    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(bar.behavior, SnackBarBehavior.floating);
    final margin = bar.margin! as EdgeInsets;
    expect(margin.bottom, OmniSpacing.xxl);
    expect(margin.left, OmniSpacing.base);
  });
}
