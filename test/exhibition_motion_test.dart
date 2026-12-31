import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salone_transport_hub/models/models.dart';
import 'package:salone_transport_hub/widgets/trip_stepper.dart';

void main() {
  testWidgets('Confirmed ride has a readable large text progress summary',
      (t) async {
    await t.pumpWidget(const MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(2)),
            child:
                Scaffold(body: TripStepper(status: RequestStatus.confirmed)))));
    expect(find.text('Step 3 of 4: Confirmed'), findsOneWidget);
  });
  testWidgets('Reduced motion skips the progress transition', (t) async {
    await t.pumpWidget(const MaterialApp(
        home: MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child:
                Scaffold(body: TripStepper(status: RequestStatus.completed)))));
    for (final widget
        in t.widgetList<AnimatedContainer>(find.byType(AnimatedContainer))) {
      expect(widget.duration, Duration.zero);
    }
    expect(find.byIcon(Icons.check), findsNWidgets(4));
  });
}
