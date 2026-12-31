import 'package:flutter/material.dart';
import '../../services/ride_history.dart';
import '../../services/trip_sync.dart';
import '../../state/app_state.dart';

class EarningsScreen extends StatefulWidget {
  const EarningsScreen({super.key});
  @override
  State<EarningsScreen> createState() => _EarningsScreenState();
}

class _EarningsScreenState extends State<EarningsScreen> {
  bool weekly = false;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Driver earnings')),
      body: ListenableBuilder(
          listenable: AppState.instance,
          builder: (ctx, _) {
            final now = DateTime.now();
            final from =
                DateTime(now.year, now.month, now.day - (weekly ? 6 : 0));
            final until = DateTime(now.year, now.month, now.day + 1);
            final rows = TripSync.instance.boards['trips'] ?? [];
            final totals = confirmedEarnings(rows, from, until);
            final pending = rows.where((r) =>
                r['payment_status'] ==
                'reported; awaiting driver confirmation');
            return RefreshIndicator(
                onRefresh: TripSync.instance.refresh,
                child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      Wrap(spacing: 8, children: [
                        for (final w in [false, true])
                          ChoiceChip(
                              label: Text(w ? 'Last 7 days' : 'Today'),
                              selected: weekly == w,
                              onSelected: (_) => setState(() => weekly = w))
                      ]),
                      Text('Confirmed earnings',
                          style: Theme.of(ctx).textTheme.headlineSmall),
                      if (totals.isEmpty)
                        const Text(
                            'No confirmed driver payments in this period.'),
                      for (final e in totals.entries)
                        ListTile(
                            title: Text(e.key),
                            trailing: Text(e.value.toStringAsFixed(2))),
                      for (final r in rows)
                        if (confirmedEarnings([r], from, until).isNotEmpty)
                          ListTile(
                              title: Text(
                                  '${r['code']} · ${r['pickup']} → ${r['destination']}'),
                              subtitle: Text(
                                  '${r['paid']} · ${r['currency']} ${r['amount']}')),
                      const Divider(),
                      Text('Awaiting your confirmation · all dates',
                          style: Theme.of(ctx).textTheme.titleMedium),
                      if (pending.isEmpty) const Text('No payments waiting.'),
                      for (final r in pending)
                        ListTile(
                            title: Text('${r['code']} · ${r['paid']}'),
                            subtitle: Text(
                                '${r['currency']} ${r['amount']} · Open My trips to review.')),
                    ]));
          }));
}
