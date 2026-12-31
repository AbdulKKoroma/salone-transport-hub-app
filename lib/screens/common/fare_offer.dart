import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/session.dart';
import '../../services/trip_sync.dart';

class FareOffer extends StatefulWidget {
  const FareOffer({super.key, required this.ride});
  final Map<String, dynamic> ride;
  @override
  State<FareOffer> createState() => _FareOfferState();
}

class _FareOfferState extends State<FareOffer> {
  Map<String, dynamic>? offer;
  bool loading = true, busy = false;
  String message = '';
  final price = TextEditingController();
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    price.dispose();
    super.dispose();
  }

  Future<void> load() async {
    try {
      final value = await Session.auth.client
          .from('ride_offers')
          .select()
          .eq('ride', widget.ride['id'])
          .maybeSingle();
      if (mounted) {
        setState(() {
          offer = value;
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
            () => message = 'Could not load the fare. Tap refresh to retry.');
      }
    }
  }

  Future<void> send(String op) async {
    final amount = double.tryParse(price.text.trim());
    if (op == 'offer' && (amount == null || !amount.isFinite || amount <= 0)) {
      setState(() => message = 'Enter a positive amount in leones.');
      return;
    }
    if (busy) return;
    setState(() => busy = true);
    try {
      await Session.auth.client.rpc('negotiate_ride', params: {
        'target': widget.ride['id'],
        'expected': offer?['revision'] ?? 0,
        'operation': op,
        'price': op == 'offer' ? amount : null
      });
      price.clear();
      if (mounted) setState(() => message = 'Fare updated.');
      await TripSync.instance.refresh();
    } on PostgrestException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Check the latest offer before retrying.');
      }
    } finally {
      await load();
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final own =
        offer?['proposed_by'] == Session.auth.client.auth.currentUser?.id;
    final pending = offer?['state'] == 'offered',
        accepted = offer?['state'] == 'accepted';
    return Scaffold(
        appBar: AppBar(title: const Text('Agree a fare'), actions: [
          IconButton(
              onPressed: load,
              tooltip: 'Refresh offer',
              icon: const Icon(Icons.refresh))
        ]),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Text(
              '${widget.ride['code']} · ${widget.ride['pickup']} → ${widget.ride['destination']}'),
          if ((offer?['ceiling'] ?? widget.ride['amount']) != null)
            Text(
                "Original maximum · NLe ${offer?['ceiling'] ?? widget.ride['amount']}"),
          if (loading) const LinearProgressIndicator(),
          if (offer != null)
            ListTile(
                title: Text("NLe ${offer!['amount']} · ${offer!['state']}"),
                subtitle:
                    Text(own ? 'Your offer' : 'Other participant’s offer')),
          if (!loading && !accepted && (!pending || !own)) ...[
            TextField(
                controller: price,
                decoration: const InputDecoration(
                    labelText: 'Proposed total fare (NLe)'),
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true)),
            OutlinedButton(
                onPressed: busy ? null : () => send('offer'),
                child: Text(pending ? 'Counter-offer' : 'Propose fare'))
          ],
          if (pending && !own)
            FilledButton(
                onPressed: busy ? null : () => send('accept'),
                child: const Text('Accept this fare')),
          if (pending)
            TextButton(
                onPressed: busy ? null : () => send('decline'),
                child: Text(own ? 'Withdraw offer' : 'Decline offer')),
          if (message.isNotEmpty) Text(message)
        ]));
  }
}
