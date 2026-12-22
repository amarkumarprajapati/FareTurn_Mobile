import 'package:bus_connect/features/ride/ride_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Ride loading moves the dots and shows no progress line', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: RideLoading(label: 'Loading')),
      ),
    );
    final dots = find.descendant(
      of: find.byType(RideLoading),
      matching: find.byType(Transform),
    );
    final offset = tester.widget<Transform>(dots.first).transform.storage[13];
    await tester.pump(const Duration(milliseconds: 180));

    expect(
      tester.widget<Transform>(dots.first).transform.storage[13],
      isNot(offset),
    );
    expect(find.byType(LinearProgressIndicator), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Ride loading has a static indicator with reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: RideLoading(label: 'Updating ride', compact: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.more_horiz_rounded), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
}
