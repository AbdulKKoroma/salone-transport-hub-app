import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/app_routes.dart';
import '../../core/session.dart';
import '../../services/auth_service.dart';
import '../../widgets/responsive_body.dart';

const notices = <String, String>{
  'Privacy and location':
      'The connected app stores account, ride, payment and audit records in Supabase. Your assigned trip partner can see your contact number during pickup and travel. Sharing your position is optional. While the trip is open, your partner can see recent positions. Stop sharing on the trip screen. Optional Android alerts send a device registration token to the backend and Google Firebase. Lock-screen messages contain no child names, route or fare. You can disable alerts in Settings. Profile thumbnails are visible to the owner and their current trip partner. Map tiles are requested from OpenStreetMap when the map is displayed.',
  'Terms of use':
      'Adults create accounts and manage trips for children. Use an account you control. Share accurate pickup and fare details. Choose a pickup landmark that both parties can identify. Trips depend on driver acceptance and passenger confirmation. This student service does not dispatch emergency assistance.',
  'Payments and disagreements':
      'New bookings use leones (NLe). New merchant collections are paused during provider verification. If you choose direct payment instead, pay the assigned driver separately in cash or through Orange Money or Afrimoney. Report payment only after paying. Drivers should check cash or wallet history before confirming. For a mismatch, keep the trip code and open Payment cases to follow a dispute reported by your driver. Never share a wallet PIN or verification code.',
  'Regular rides and school handovers': 'A guardian can nominate a separate school collector and request an independently reviewed driver. We store adult account links, the schedule, a child count and timed handover events. Child names, faces and device locations are not collected. Only assigned adults may access the operational handover view. Payment and schedule disputes require an authorised reviewer.',
  'Account deletion':
      'Export your records first. An account without shared trips or incident records can be deleted immediately. Staff accounts, suspended accounts and accounts with shared records are queued for review to protect receipts, incident records and audit history. Your request is available to an authorised administrator. Deletion requires a recent sign-in.',
};

class PrivacyCenter extends StatefulWidget {
  const PrivacyCenter({super.key, this.openDeletion = false});
  final bool openDeletion;
  @override
  State<PrivacyCenter> createState() => _PrivacyCenterState();
}

class _PrivacyCenterState extends State<PrivacyCenter> {
  @override
  void initState() {
    super.initState();
    if (widget.openDeletion) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            AuthService.enabled &&
            Session.auth.client.auth.currentUser != null) {
          handle(true);
        }
      });
    }
  }

  bool busy = false;
  String feedback = '';
  Future<void> handle(bool delete) async {
    if (busy) return;
    setState(() {
      busy = true;
      feedback = '';
    });
    try {
      if (delete) {
        String typed = '';
        final yes = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
                  title: const Text('Delete my account?'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(notices['Account deletion']!),
                    TextField(
                        decoration: const InputDecoration(
                            labelText: 'Type DELETE to confirm'),
                        onChanged: (s) => typed = s),
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Keep account')),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, typed == 'DELETE'),
                        child: const Text('Submit deletion')),
                  ],
                ));
        if (yes != true || !mounted) return;
        final result = await Session.auth.client
            .rpc('close_my_account', params: {'confirmation': 'DELETE'});
        if (result == 'deleted') {
          await Session.logout();
          if (mounted) {
            Navigator.of(context)
                .pushNamedAndRemoveUntil(AppRoutes.welcome, (_) => false);
          }
          return;
        }
        feedback =
            'Deletion request saved for review. An authorised administrator can review your request.';
      } else {
        final result = await Session.auth.client.rpc('export_my_account');
        if (!mounted) return;
        await Navigator.push(
            context,
            MaterialPageRoute<void>(
                builder: (_) => ExportView(
                    data: const JsonEncoder.withIndent('  ').convert(result))));
      }
    } on PostgrestException catch (e) {
      feedback = e.message;
    } catch (_) {
      feedback =
          'Could not finish. Check your connection and sign-in before retrying.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signed =
        AuthService.enabled && Session.auth.client.auth.currentUser != null;
    return Scaffold(
        appBar: AppBar(title: const Text('Privacy and account')),
        body: SafeArea(
            child: ResponsiveBody(
                child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (signed)
              OutlinedButton.icon(
                  onPressed: busy ? null : () => handle(false),
                  icon: const Icon(Icons.download),
                  label: const Text('Export my data')),
            for (final entry in notices.entries)
              ExpansionTile(title: Text(entry.key), children: [
                Padding(
                    padding: const EdgeInsets.all(16), child: Text(entry.value))
              ]),
            if (feedback.isNotEmpty)
              Semantics(liveRegion: true, child: Text(feedback)),
            if (busy) const LinearProgressIndicator(),
            if (signed)
              TextButton.icon(
                  style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error),
                  onPressed: busy ? null : () => handle(true),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete my account')),
          ],
        ))));
  }
}

class ExportView extends StatelessWidget {
  const ExportView({super.key, required this.data});
  final String data;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('My account export')),
      body: SafeArea(
          child: ResponsiveBody(
              child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
              'This JSON contains personal information. Copy it only to a private destination.'),
          if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
            OutlinedButton.icon(
                icon: const Icon(Icons.save_alt),
                label: const Text('Save JSON file'),
                onPressed: () async {
                  try {
                    final saved =
                        await const MethodChannel('salone/account_export')
                            .invokeMethod<bool>('saveJson', data);
                    if (saved == true && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Account export saved.')));
                    }
                  } on PlatformException {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text(
                              'Choose another location or use Copy JSON export.')));
                    }
                  }
                }),
          OutlinedButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('Copy JSON export'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: data));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Copied. Paste into a private file.')));
                }
              }),
          SelectableText(data),
        ],
      ))));
}
