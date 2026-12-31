import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/session.dart';
import '../../services/trip_sync.dart';

Future<String?> caseReason(BuildContext context, String title) async {
  var text = '';
  return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => AlertDialog(
                  title: Text(title),
                  content: TextField(
                      maxLength: 300,
                      minLines: 2,
                      maxLines: 4,
                      decoration: const InputDecoration(
                          labelText: 'Reason',
                          helperText:
                              'Leave out wallet PINs and account numbers.'),
                      onChanged: (v) => set(() => text = v.trim())),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: text.length < 3
                            ? null
                            : () => Navigator.pop(ctx, text),
                        child: const Text('Submit'))
                  ])));
}

class PaymentCases extends StatefulWidget {
  const PaymentCases({super.key, this.admin = false});
  final bool admin;
  @override
  State<PaymentCases> createState() => _PaymentCasesState();
}

class _PaymentCasesState extends State<PaymentCases> {
  List<Map<String, dynamic>>? cases;
  String error = '';
  bool busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final data = await Session.auth.client
          .from('payment_cases')
          .select()
          .order('opened', ascending: false)
          .limit(100);
      if (mounted) {
        setState(() {
          cases = data;
          error = '';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Could not load cases. Tap refresh to retry.');
      }
    }
  }

  Future<void> resolve(int id, String result) async {
    final why = await caseReason(
        context,
        result == 'received'
            ? 'Confirm evidence of receipt'
            : 'Record unpaid fare');
    if (!mounted || why == null || busy) return;
    setState(() => busy = true);
    try {
      await Session.auth.client.rpc('resolve_payment_case',
          params: {'case_id': id, 'result': result, 'explanation': why});
      await load();
      await TripSync.instance.refresh();
    } on PostgrestException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Refresh before retrying the decision.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Payment cases'), actions: [
        IconButton(
            onPressed: load,
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh))
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        if (error.isNotEmpty) Text(error),
        if (cases == null && error.isEmpty) const LinearProgressIndicator(),
        if (cases?.isEmpty == true) const Text('No payment cases to review.'),
        for (final c in cases ?? <Map<String, dynamic>>[])
          Card(
              child: ExpansionTile(
                  title: Text(
                      "REQ-${c['ride']} · ${c['outcome'] ?? 'Awaiting review'}"),
                  subtitle: Text(c['reason']),
                  children: [
                if (c['decision'] != null)
                  ListTile(
                      title: const Text('Decision'),
                      subtitle: Text(c['decision'])),
                if (widget.admin && c['outcome'] == null)
                  Wrap(children: [
                    TextButton(
                        onPressed:
                            busy ? null : () => resolve(c['id'], 'received'),
                        child: const Text('Receipt verified')),
                    TextButton(
                        onPressed:
                            busy ? null : () => resolve(c['id'], 'unpaid'),
                        child: const Text('Fare unpaid'))
                  ]),
              ])),
      ]));
}
