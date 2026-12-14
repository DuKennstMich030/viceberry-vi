import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:palmgrid_guide/widgets/crew_qr.dart';

void main() {
  testWidgets('Crew QR renders without an exception', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: CrewQrWidget(data: 'https://example.com', size: 160),
        ),
      ),
    );
    expect(find.byType(CrewQrWidget), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
