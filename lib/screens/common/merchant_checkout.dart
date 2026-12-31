import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/session.dart';
import '../../services/trip_sync.dart';

class MerchantCheckout extends StatefulWidget {
  const MerchantCheckout({super.key, required this.ride});
  final int ride;
  @override
  State<MerchantCheckout> createState() => _MerchantCheckoutState();
}

class _MerchantCheckoutState extends State<MerchantCheckout> {
  bool busy = false;
  String message = '';
  Future<void> invoke(String action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final response = await Session.auth.client.functions.invoke(
          'orange-checkout',
          body: {'ride': widget.ride, 'action': action});
      final result = Map<String, dynamic>.from(response.data as Map);
      final url = Uri.tryParse(result['url']?.toString() ?? '');
      if (action == 'start' &&
          result['state'] == 'pending' &&
          url?.scheme == 'https') {
        final opened =
            await launchUrl(url!, mode: LaunchMode.externalApplication);
        message = opened
            ? 'After paying Orange, return here and check your payment.'
            : 'Checkout could not open. Resume checkout to try again.';
      } else {
        message = switch (result['state']) {
          'paid' =>
            'Orange confirmed receipt by the merchant. Open your trip for the receipt.',
          'failed' =>
            'Orange reported that this checkout ended without payment.',
          'creating' =>
            'Your order is being reconciled. Keep your trip code and avoid a second payment.',
          'pending' => 'Waiting for Orange to confirm payment.',
          'none' => 'No merchant order for this ride.',
          _ => 'Refresh to check the order.'
        };
      }
      await TripSync.instance.refresh();
    } catch (_) {
      message =
          'Checkout is unavailable or awaiting reconciliation. Check status before paying again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Pay the merchant with Orange Money',
            style: Theme.of(context).textTheme.titleMedium),
        const Text(
            'Orange opens its own checkout. Authorise the amount there. Use this only if you have not already paid the driver.'),
        FilledButton(
            onPressed: busy ? null : () => invoke('start'),
            child: const Text('Open or resume Orange checkout')),
        TextButton(
            onPressed: busy ? null : () => invoke('check'),
            child: const Text('Check merchant payment status')),
        if (message.isNotEmpty)
          Semantics(liveRegion: true, child: Text(message)),
        const Divider()
      ]);
}
