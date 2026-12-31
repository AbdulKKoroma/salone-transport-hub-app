import 'package:flutter/material.dart';
import '../core/session.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../screens/common/live_rides_view.dart';
import '../screens/common/regular_rides.dart';
import '../screens/common/school_handovers.dart';

final alertNavigator = GlobalKey<NavigatorState>();
Future<void> openAlert(int id, String owner) async {
  final client = Session.auth.client;
  if (client.auth.currentUser?.id != owner) return;
  try {
    final row = await client
        .from('notifications')
        .select('message,request_id')
        .eq('notification_id', id)
        .eq('recipient_id', owner)
        .maybeSingle();
    if (row == null || client.auth.currentUser?.id != owner) return;
    final text = row['message'] as String;
    final user = AppState.instance.currentUser;
    if (user == null) return;
    Widget page;
    if (text.toLowerCase().contains('school') ||
        text.contains('scheduled trip')) {
      page = const SchoolHandovers();
    } else if (text.contains('PLAN-') || text.contains('LEG-')) {
      page = RegularRides(driver: user.role == UserRole.driver);
    } else if (row['request_id'] is int &&
        user.role != UserRole.administrator) {
      final board = user.role == UserRole.passenger
          ? 'passenger'
          : text.startsWith('New ')
              ? 'incoming'
              : 'trips';
      page = Scaffold(
          appBar: AppBar(title: const Text('Ride')),
          body: SafeArea(
              child: LiveRidesView(
                  board: board, selectedId: row['request_id'] as int)));
    } else {
      page = Scaffold(
          appBar: AppBar(title: const Text('Notification')),
          body: SafeArea(
              child: Padding(
                  padding: const EdgeInsets.all(20), child: Text(text))));
    }
    alertNavigator.currentState
        ?.push(MaterialPageRoute<void>(builder: (_) => page));
    await client
        .from('notifications')
        .update({'is_read': true})
        .eq('notification_id', id)
        .eq('recipient_id', owner);
  } catch (_) {
    final context = alertNavigator.currentContext;
    if (context != null && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(
          content: Text(
              'Could not open that update. Check your connection and try again.')));
    }
  }
}
