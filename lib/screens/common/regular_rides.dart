import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/session.dart';
import 'school_day.dart';
import 'school_handovers.dart';

String dayString(DateTime day) => day.toIso8601String().substring(0, 10);
String clock(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

class RegularOffer extends StatefulWidget {
  const RegularOffer({super.key, required this.ride});
  final Map<String, dynamic> ride;
  @override
  State<RegularOffer> createState() => _RegularOfferState();
}

class _RegularOfferState extends State<RegularOffer> {
  late DateTime first =
      DateUtils.dateOnly(DateTime.now().toUtc()).add(const Duration(days: 1));
  int weeks = 1;
  bool school = false, consent = false;
  int children = 1;
  String receiver = "";
  TimeOfDay out = const TimeOfDay(hour: 7, minute: 30),
      back = const TimeOfDay(hour: 16, minute: 0);
  bool busy = false;
  String error = '';
  Future<void> submit() async {
    if (busy) return;
    if (out.hour * 60 + out.minute >= back.hour * 60 + back.minute) {
      setState(() => error = 'Choose a return after the outward departure.');
      return;
    }
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await Session.auth.client
          .rpc(school ? 'offer_school_ride' : 'offer_regular_ride', params: {
        if (school) ...{
          'consent': consent,
          'receiver': receiver,
          'riders': children
        },
        'ride': widget.ride['id'],
        'first_day': dayString(first),
        'last_day': dayString(first.add(Duration(days: weeks * 7 - 1))),
        'outward': clock(out),
        'homeward': clock(back)
      });
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
            () => error = 'Check your connection and retry this same offer.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Regular ride offer')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('${widget.ride['pickup']} → ${widget.ride['destination']}',
            style: Theme.of(context).textTheme.titleLarge),
        Text(
            'Previous trip ${widget.ride['code']} · ${widget.ride['contact_name'] ?? 'Your driver'}'),
        const Text(
            'Invite this driver to a weekday arrangement. The return leg follows the reverse route. Times use Sierra Leone local time.'),
        SwitchListTile(
            title: const Text('School-run pilot'),
            subtitle: const Text(
                'Requires a reviewed driver and a separate school collector account.'),
            value: school,
            onChanged: (v) => setState(() => school = v)),
        if (school) ...[
          TextField(
              decoration: const InputDecoration(
                  labelText: 'School collector account username'),
              onChanged: (v) => setState(() => receiver = v.trim())),
          Wrap(spacing: 8, children: [
            for (var n = 1; n <= 4; n++)
              ChoiceChip(
                  label: Text('$n children'),
                  selected: children == n,
                  onSelected: (_) => setState(() => children = n))
          ]),
          CheckboxListTile(
              title: const Text(
                  'I am authorised to arrange these journeys. I consent to storing the rider count, nominated adults, schedule and handover events.'),
              value: consent,
              onChanged: (v) => setState(() => consent = v == true))
        ],
        ListTile(
            title: const Text('First day'),
            subtitle: Text(dayString(first)),
            onTap: () async {
              final today = DateUtils.dateOnly(DateTime.now().toUtc());
              final d = await showDatePicker(
                  context: context,
                  initialDate: first,
                  firstDate: today,
                  lastDate: today.add(const Duration(days: 90)));
              if (d != null && mounted) setState(() => first = d);
            }),
        Wrap(spacing: 8, children: [
          for (final w in [1, 2, 3, 4])
            ChoiceChip(
                label: Text('$w ${w == 1 ? 'week' : 'weeks'}'),
                selected: w == weeks,
                onSelected: (_) => setState(() => weeks = w))
        ]),
        for (final returning in [false, true])
          ListTile(
              title: Text(returning ? 'Return departure' : 'Outward departure'),
              subtitle: Text(clock(returning ? back : out)),
              onTap: () async {
                final t = await showTimePicker(
                    context: context, initialTime: returning ? back : out);
                if (t != null && mounted) {
                  setState(() {
                    if (returning) {
                      back = t;
                    } else {
                      out = t;
                    }
                  });
                }
              }),
        if (error.isNotEmpty) Text(error),
        FilledButton(
            onPressed: busy || (school && (!consent || receiver.isEmpty))
                ? null
                : submit,
            child: Text(busy ? 'Sending…' : 'Send to this driver'))
      ]));
}

class RegularRides extends StatefulWidget {
  const RegularRides({super.key, required this.driver});
  final bool driver;
  @override
  State<RegularRides> createState() => _RegularRidesState();
}

class _RegularRidesState extends State<RegularRides> {
  List<Map<String, dynamic>> rows = [];
  String error = '';
  bool loading = true, writing = false, reading = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    load();
    timer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) load();
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    if (reading) return;
    reading = true;
    try {
      final data = await Session.auth.client
          .from('regular_plans')
          .select(
              '*,transport_requests(pickup_label,destination_label,request_code),regular_legs(id,departure,return_leg,state,trip_events(id,event,happened_at))')
          .order('id', ascending: false)
          .limit(20);
      if (mounted) {
        setState(() {
          rows = data;
          error = '';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => error =
            'Could not refresh schedules. Check your connection and retry.');
      }
    } finally {
      reading = false;
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> act(String rpc, Map<String, dynamic> params) async {
    if (writing) return;
    setState(() => writing = true);
    try {
      final answer = await Session.auth.client.rpc(rpc, params: params);
      if (!mounted) return;
      if (params['action'] == 'code') {
        await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: const Text('Your pickup code'),
                    content: Text(
                        '$answer\nGive this to your assigned driver in person. Valid for up to ten minutes.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close'))
                    ]));
      } else if (answer is String) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(answer)));
      }
      await load();
    } on PostgrestException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Refresh the schedule before retrying.');
      }
    } finally {
      if (mounted) setState(() => writing = false);
    }
  }

  Future<void> legAction(int id, String cmd) async {
    String? code;
    if (cmd == 'depart') {
      String typed = '';
      code = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('Passenger pickup code'),
                  content: TextField(
                      maxLength: 6,
                      keyboardType: TextInputType.number,
                      onChanged: (v) => typed = v),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, typed),
                        child: const Text('Verify and start'))
                  ]));
      if (code == null) return;
    }
    await act(
        'regular_leg_action', {'leg': id, 'action': cmd, 'pickup_code': code});
  }

  Widget leg(Map l) {
    final state = l['state'];
    final events = List<Map>.from(l['trip_events'])
      ..sort((a, b) => a['id'].compareTo(b['id']) as int);
    final commands = <String, String>{};
    if (widget.driver) {
      if (state == 'scheduled') commands['arrive'] = 'Mark arrival';
      if (state == 'arrived') commands['depart'] = 'Verify pickup code';
      if (state == 'travelling') commands['finish'] = 'Complete leg';
    } else {
      if (state == 'scheduled') commands['skip'] = 'Skip this leg';
      if (state == 'arrived') commands['code'] = 'Show pickup code';
    }
    return ExpansionTile(
        key: PageStorageKey('leg-${l['id']}'),
        title: Text(
            "${l['return_leg'] ? 'Return' : 'Outward'} · ${l['departure'].toString().substring(0, 16).replaceAll('T', ' ')}"),
        subtitle: Text('LEG-${l['id']} · $state'),
        children: [
          for (final e in events)
            ListTile(
                title: Text(e['event']),
                subtitle: Text(e['happened_at']
                    .toString()
                    .substring(0, 19)
                    .replaceAll('T', ' '))),
          for (final item in commands.entries)
            TextButton(
                onPressed: writing
                    ? null
                    : () async {
                        if (item.key == 'skip' &&
                            !await confirmChange(
                                context, 'Skip this departure?')) {
                          return;
                        }
                        await legAction(l['id'], item.key);
                      },
                child: Text(item.value))
        ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Regular rides'), actions: [
        IconButton(
            onPressed: load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh schedules')
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        ListTile(
            leading: const Icon(Icons.verified_user_outlined),
            title: const Text('School handovers'),
            subtitle: const Text(
                'Collector invitations, pickup codes and trip timeline'),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const SchoolHandovers()))),
        if (!widget.driver)
          ListTile(
              leading: const Icon(Icons.school_outlined),
              title: const Text('School-run walkthrough'),
              subtitle: const Text('Fictional family · interactive example'),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SchoolDay()))),
        if (loading) const LinearProgressIndicator(),
        if (error.isNotEmpty) Text(error),
        if (!loading && rows.isEmpty)
          Text(widget.driver
              ? 'Private offers from previous passengers appear here.'
              : 'Open a completed ride in History & payments and choose Book this driver again.'),
        for (final p in rows)
          Builder(builder: (_) {
            final r = p['transport_requests'] as Map?;
            final legs = List<Map>.from(p['regular_legs'])
              ..sort((a, b) => a['departure'].compareTo(b['departure']) as int);
            return Card(
                child: ExpansionTile(
                    key: PageStorageKey('plan-${p['id']}'),
                    title: Text(
                        "${r?['pickup_label'] ?? 'Pickup'} → ${r?['destination_label'] ?? 'Destination'}"),
                    subtitle: Text(
                        "PLAN-${p['id']} · ${p['state']}\n${p['first_day']} – ${p['last_day']} · weekdays"),
                    children: [
                  if (widget.driver && p['state'] == 'offered')
                    Wrap(children: [
                      for (final d in ['accepted', 'declined'])
                        TextButton(
                            onPressed: writing
                                ? null
                                : () => act('answer_regular_ride',
                                    {'plan': p['id'], 'decision': d}),
                            child: Text(d == 'accepted'
                                ? 'Accept schedule'
                                : 'Decline'))
                    ]),
                  if (!widget.driver &&
                      ['offered', 'accepted'].contains(p['state']))
                    TextButton(
                        onPressed: writing
                            ? null
                            : () async {
                                if (await confirmChange(
                                    context, 'Cancel the remaining schedule?')) {
                                  await act('answer_regular_ride', {
                                    'plan': p['id'],
                                    'decision': 'cancelled'
                                  });
                                }
                              },
                        child: const Text('Cancel arrangement')),
                  if (p['state'] == 'accepted')
                    for (final l in legs) leg(l)
                  else
                    ListTile(
                        title: Text(
                            "${p['outward']} outward · ${p['homeward']} return"))
                ]));
          })
      ]));
}

Future<bool> confirmChange(BuildContext context, String title) async =>
    await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(title: Text(title), actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Keep schedule')),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Confirm'))
            ])) ??
    false;
