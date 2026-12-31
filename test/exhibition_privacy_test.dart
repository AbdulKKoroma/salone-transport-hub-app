import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:salone_transport_hub/screens/common/privacy_center.dart';

void main() {
  testWidgets('Guest can inspect payment policy without account controls',
      (t) async {
    await t.pumpWidget(const MaterialApp(home: PrivacyCenter()));
    expect(find.text('Delete my account'), findsNothing);
    await t.tap(find.text('Payments and disagreements'));
    await t.pumpAndSettle();
    expect(find.textContaining('Orange Money or Afrimoney'), findsOneWidget);
  });
  testWidgets('Account export offers explicit copy and selectable JSON',
      (t) async {
    await t
        .pumpWidget(const MaterialApp(home: ExportView(data: '{"trips":[]}')));
    expect(find.text('Copy JSON export'), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
  });
  testWidgets('Android export saves only after the user taps Save', (t) async {
    const channel = MethodChannel('salone/account_export');
    final calls = <MethodCall>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await t
        .pumpWidget(const MaterialApp(home: ExportView(data: '{"trips":[]}')));
    expect(calls, isEmpty);
    await t.tap(find.text('Save JSON file'));
    await t.pumpAndSettle();
    expect(calls.single.method, 'saveJson');
    expect(calls.single.arguments, '{"trips":[]}');
    expect(find.text('Account export saved.'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
