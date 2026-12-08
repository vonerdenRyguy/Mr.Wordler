import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/screens/privacy_screen.dart';

void main() {
  testWidgets('the privacy page lists what is kept and says no ads', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyScreen()));
    expect(find.text('On your phone'), findsOneWidget);
    expect(find.text('If you join a family online'), findsOneWidget);
    expect(find.text('No ads, no selling', skipOffstage: false), findsOneWidget);
  });
}
