import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salone_transport_hub/screens/common/regular_rides.dart';
import 'package:salone_transport_hub/screens/common/school_day.dart';
import 'package:salone_transport_hub/screens/common/journey_payment.dart';
import 'package:salone_transport_hub/screens/driver/earnings_screen.dart';
import 'package:salone_transport_hub/services/trip_sync.dart';

void main() {
  testWidgets('school offer requires receiver and guardian consent',
      (tester) async {
    tester.view.devicePixelRatio=1; tester.view.physicalSize=const Size(500,1700); addTearDown(tester.view.resetPhysicalSize);addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MaterialApp(
        home: RegularOffer(ride: {
      'id': 1,
      'code': 'REQ-1',
      'pickup': 'A',
      'destination': 'B',
      'seats': 2
    })));
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Send to this driver'));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull);
    await tester.ensureVisible(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'collector');
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pump();
    await tester.ensureVisible(find.byType(FilledButton));
    expect(tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull);
  });
  testWidgets('earnings separate outstanding and confirmed amounts',
      (tester) async {
    final sync = TripSync.instance;
    addTearDown(sync.reset);
    sync.boards['trips'] = [
      {
        'status': 'completed',
        'payment_status': 'confirmed',
        'confirmed_at': DateTime.now().toIso8601String(),
        'currency': 'NLe',
        'amount': 24,
        'paid': 'Cash',
        'code': 'REQ-1'
      },
      {
        'status': 'completed',
        'payment_status': 'received by merchant',
        'confirmed_at': DateTime.now().toIso8601String(),
        'currency': 'NLe',
        'amount': 111,
        'paid': 'Orange Money',
        'code': 'REQ-2'
      },
      {
        'status': 'completed',
        'payment_status': 'reported; awaiting driver confirmation',
        'amount': 15,
        'paid': 'Cash',
        'code': 'REQ-3'
      }
    ];
    await tester.pumpWidget(const MaterialApp(home: EarningsScreen()));
    expect(find.text('24.00'), findsOneWidget);
    expect(find.textContaining('REQ-3'), findsOneWidget);
    expect(find.textContaining('REQ-2'), findsNothing);
  });
  testWidgets('school walkthrough replays both handovers without a backend',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SchoolDay()));
    for (var i = 0; i < 9; i++) {
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
    }
    expect(find.text('Both handovers completed in the walkthrough.'),
        findsOneWidget);
    await tester.scrollUntilVisible(
        find.text('Replay from morning pickup'), 160);
    await tester.tap(find.text('Replay from morning pickup'));
    await tester.pumpAndSettle();
    expect(find.byType(FilledButton), findsOneWidget);
  });
  testWidgets('merchant settlement has a receipt', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: JourneyReceipt(row: {
      'payment_status': 'received by merchant',
      'amount': 24,
      'currency': 'NLe',
      'receipt_id': 32,
      'code': 'REQ-1',
      'paid': 'Orange Money'
    })));
    expect(find.text('Payment receipt'), findsOneWidget);
  });
}
