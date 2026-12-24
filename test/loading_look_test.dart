import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:namer_app/ui/chunky_card.dart';
import 'package:namer_app/ui/friendly_error.dart';
import 'package:namer_app/ui/loading_screen.dart';

void main() {
  double opacity(WidgetTester t) => t.widget<Opacity>(find.byType(Opacity)).opacity;

  testWidgets('a quick load shows nothing, a slow one the hopping tile', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: WordlerLoading()));
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacity(tester), 0);
    await tester.pump(const Duration(milliseconds: 300));
    expect(opacity(tester), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the start-up tile is in the very middle, and still with Reduce motion', (tester) async {
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: MaterialApp(useInheritedMediaQuery: true, home: LoadingScreen()),
    ));
    final middle = tester.getCenter(find.byType(HoppingTile));
    expect(middle, tester.getCenter(find.byType(Scaffold)));
    final before = tester.getCenter(find.text('W'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(tester.getCenter(find.text('W')), before);
  });

  testWidgets('a broken page is explained, even with nothing around it', (tester) async {
    await tester.pumpWidget(const FriendlyError());
    expect(find.textContaining('Go back and try again'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a card you can tap pushes in and acts once', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
        home: Center(child: ChunkyCard(onTap: () => taps++, child: const Text('Open')))));
    final up = tester.getTopLeft(find.text('Open')).dy;
    final finger = await tester.startGesture(tester.getCenter(find.text('Open')));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.getTopLeft(find.text('Open')).dy, greaterThan(up));
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Open')).dy, up);
    expect(taps, 1);
  });
}
