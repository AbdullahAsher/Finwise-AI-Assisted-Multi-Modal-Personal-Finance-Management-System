// Basic Flutter widget test for Finwise app.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Finwise app placeholder test', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Text('Finwise'),
        ),
      ),
    );
    expect(find.text('Finwise'), findsOneWidget);
  });
}
