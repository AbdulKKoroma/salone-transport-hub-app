import 'package:salone_transport_hub/widgets/nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salone_transport_hub/core/validators.dart';
import 'package:salone_transport_hub/screens/common/journey_payment.dart';

void main() {
  test('Registration requires a longer password', () {
    expect(Validators.password('short'), isNotNull);
    expect(Validators.password('long test phrase'), isNull);
  });
  testWidgets(
      'A legacy trip without an agreed fare cannot self-price at checkout',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: JourneyPayment(
            ride: {'id': 1, 'code': 'REQ-1', 'currency': 'NLe'})));
    expect(find.textContaining('no agreed fare'), findsOneWidget);
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(
                FilledButton, 'I paid · request confirmation'))
            .onPressed,
        isNull);
  });

  testWidgets(
      'Dashboard navigation changes from phone tabs to a wide-screen rail',
      (tester) async {
    final bar = NavBar(items: const [
      NavItem('Home', Icons.home, Icons.home),
      NavItem('Alerts', Icons.notifications, Icons.notifications)
    ], index: 0, onTap: (_) {});
    Future<void> render(double width) async {
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpWidget(MaterialApp(
          home: Builder(
              builder: (context) => Scaffold(
                  body: bar.around(context, const Text('Trip overview')),
                  bottomNavigationBar: NavBar.wide(context) ? null : bar))));
    }

    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await render(360);
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    await render(1024);
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('Trip overview'), findsOneWidget);
  });
}
