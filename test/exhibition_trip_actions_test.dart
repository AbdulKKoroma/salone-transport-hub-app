import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salone_transport_hub/screens/common/live_rides_view.dart';
import 'package:salone_transport_hub/services/trip_sync.dart';
import 'package:salone_transport_hub/state/app_state.dart';

void main() {
  testWidgets('An unpaid completed ride keeps payment above the review action',
      (tester) async {
    final sync = TripSync.instance;
    addTearDown(sync.reset);
    sync.boards['passenger'] = [
      {
        'id': 38,
        'code': 'REQ-38',
        'pickup': 'Douzak',
        'destination': 'Devil Hole',
        'status': 'completed',
        'amount': 123,
        'currency': 'NLe',
        'seats': 1,
        'free_seats': 0,
        'mode': 'Private vehicle',
      }
    ];
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: LiveRidesView(board: 'passenger'))));
    final payment = find.text('Record payment · NLe 123');
    expect(tester.getTopLeft(payment).dy,
        lessThan(tester.getTopLeft(find.text('Rate driver / view review')).dy));
    await tester.tap(find.text('History & payments'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'REQ-38');
    AppState.instance.refresh();
    await tester.pump();
    expect(payment, findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'REQ-38');
  });
}
