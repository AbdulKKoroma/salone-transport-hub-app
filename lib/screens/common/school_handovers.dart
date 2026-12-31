import 'school_vehicle.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/session.dart';

class SchoolHandovers extends StatefulWidget {
  const SchoolHandovers({super.key});
  @override
  State<SchoolHandovers> createState() => _SchoolHandoversState();
}

class _SchoolHandoversState extends State<SchoolHandovers> {
  List<Map>? rows;
  Timer? refresh;
  bool reading = false, busy = false;
  String problem = '';
  @override
  void initState() {
    super.initState();
    load();
    refresh = Timer.periodic(const Duration(seconds: 15), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) load();
    });
  }

  @override
  void dispose() {
    refresh?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    if (reading) return;
    reading = true;
    try {
      final data = await Session.auth.client.rpc('school_board');
      if (mounted) setState(() => rows = List<Map>.from(data));
    } catch (_) {
      if (mounted) {
        setState(() => problem =
            'Check the connection and refresh the handover timeline.');
      }
    } finally {
      reading = false;
    }
  }

  Future<void> change(String name, Map<String, dynamic> params) async {
    if (busy) return;
    setState(() {
      busy = true;
      problem = '';
    });
    try {
      final result = await Session.auth.client.rpc(name, params: params);
      if (!mounted) return;
      if (params['action'] == 'code') {
        await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: const Text('Handover code'),
                    content: Text(
                        '$result\nShare this only with the assigned driver at the handover point. It expires within ten minutes.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close'))
                    ]));
      } else if (result is String) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result)));
      }
      await load();
    } on PostgrestException catch (e) {
      if (mounted) setState(() => problem = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => problem =
            'Check the timeline before retrying. Only a saved event confirms a handover.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> act(int id, String op) async {
    String? code;
    if (op == 'verify') {
      String input = '';
      code = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('Verify authorised adult'),
                  content: TextField(
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                          labelText: 'Six-digit handover code'),
                      onChanged: (v) => input = v),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, input),
                        child: const Text('Verify handover'))
                  ]));
      if (code == null) return;
    }
    if (!mounted) return;
    if (op == 'missed') {
      final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('Record missed pickup?'),
                  content: const Text(
                      'Call the guardian using your agreed contact procedure first. This records the missed pickup and sends an in-app update.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Keep waiting')),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Record missed pickup'))
                  ]));
      if (confirmed != true) return;
    }
    await change(
        'school_handover', {'target': id, 'action': op, 'provided': code});
  }

  Widget leg(Map p, Map l) {
    final role = p['role'], state = l['state'];
    final returning = l['return_leg'] == true;
    final events = List<Map>.from(l['events']);
    final reached = events.any((e) => e['event'] == 'destination arrival');
    final commands = <String, String>{};
    if (p['state'] == 'accepted' && p['consented'] == true) {
      if (role == 'driver') {
        if (state == 'scheduled') {
          if (!events.any((e) => e['event'] == 'on the way')) {
            commands['onway'] = 'On the way';
          }
          commands['arrive'] = 'Arrived at pickup';
        }
        if (state == 'arrived') {
          commands['verify'] = 'Verify collection';
          if (events.any((e) =>
              e['event'] == 'pickup arrival' &&
              DateTime.now().difference(DateTime.parse(e['time'])).inMinutes >=
                  10)) {
            commands['missed'] = 'Record missed pickup';
          }
        }
        if (state == 'travelling') {
          if (reached) {
            commands['verify'] = 'Verify final handover';
          } else {
            commands['destination'] = 'Arrived at destination';
          }
        }
      } else if ((state == 'arrived' &&
              role == (returning ? 'collector' : 'guardian')) ||
          (state == 'travelling' &&
              reached &&
              role == (returning ? 'guardian' : 'collector'))) {
        commands['code'] = 'Show my handover code';
      }
    }
    return ExpansionTile(
        key: PageStorageKey('school-${l['leg']}'),
        title: Text(
            "${returning ? 'School to home' : 'Home to school'} · ${l['departure'].toString().substring(0, 16).replaceAll('T', ' ')}"),
        subtitle: Text("LEG-${l['leg']} · $state"),
        children: [
          if(p['state']=='accepted' && p['consented']==true && !['complete','skipped'].contains(state) && l['children']!=null)
            TextButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>SchoolVehicle(leg:l['leg'],driver:role=='driver'))),icon:const Icon(Icons.location_on_outlined),label:const Text('Vehicle location')),
          if(l['contact_phone']!=null)TextButton.icon(onPressed:()async{
            final ok=await launchUrl(Uri(scheme:'tel',path:l['contact_phone']));
            if(!ok && mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text("Call ${l['contact_phone']}")));
          },icon:const Icon(Icons.call),label:Text(role=='driver'?'Call guardian':'Call driver')),
          if (l['children'] != null)
            ListTile(title: Text("Children expected: ${l['children']}")),
          for (final e in events)
            ListTile(
                title: Text(e['event']),
                subtitle: Text(e['time']
                    .toString()
                    .substring(0, 19)
                    .replaceAll('T', ' '))),
          for (final entry in commands.entries)
            TextButton(
                onPressed: busy ? null : () => act(l['leg'], entry.key),
                child: Text(entry.value))
        ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('School handovers'), actions: [
        IconButton(
            onPressed: load,
            tooltip: 'Refresh timeline',
            icon: const Icon(Icons.refresh))
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text(
            'Only the assigned adults can complete a handover. Confirm the people and the vehicle in person. A connection is required. Times are shown in Sierra Leone time.'),
        if (problem.isNotEmpty) Text(problem),
        if (rows == null && problem.isEmpty) const LinearProgressIndicator(),
        if (rows?.isEmpty == true)
          const Text(
              'No school arrangements for your account. A guardian can invite a reviewed driver and a school collector from a completed trip.'),
        for (final p in rows ?? <Map>[])
          Card(
              child: ExpansionTile(
                  title: Text("School plan ${p['plan']} · ${p['role']}"),
                  subtitle: Text(
                      "${p['first_day']} – ${p['last_day']} · ${p['state']}"),
                  children: [
                ListTile(
                    title: Text("Driver · ${p['driver']}"),
                    subtitle: Text(
                        "Guardian · ${p['guardian']}\nSchool collector · ${p['collector']}")),
                if (p['vehicle'] != null)
                  ListTile(
                      title: const Text('Checked vehicle'),
                      subtitle: Text(p['vehicle'])),
                if (p['consented'] != true && p['state'] != 'cancelled')
                  const Text(
                      'Waiting for the nominated school collector to accept.'),
                if (p['role'] == 'collector' &&
                    p['consented'] == true &&
                    ['offered', 'accepted'].contains(p['state']))
                  TextButton(
                      onPressed: busy
                          ? null
                          : () async {
                              final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (ctx) => AlertDialog(
                                          title: const Text(
                                              'Withdraw and stop this school arrangement?'),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, false),
                                                child: const Text('Keep role')),
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx, true),
                                                child: const Text('Withdraw'))
                                          ]));
                              if (confirm == true) {
                                await change('answer_school_invite',
                                    {'target': p['plan'], 'accept': false});
                              }
                            },
                      child: const Text('Withdraw collector consent')),
                if (p['role'] == 'collector' &&
                    p['consented'] != true &&
                    ['offered', 'accepted'].contains(p['state']))
                  Wrap(children: [
                    for (final yes in [true, false])
                      TextButton(
                          onPressed: busy
                              ? null
                              : () => change('answer_school_invite',
                                  {'target': p['plan'], 'accept': yes}),
                          child: Text(yes
                              ? 'Accept collector role'
                              : 'Decline invitation'))
                  ]),
                for (final l in p['legs']) leg(p, l),
              ]))
      ]));
}

Future<void> reviewSchoolDriver(
    BuildContext context, String driver, String plate) async {
  String make = '', model = '', colour = '', seats = '';
  final selected = <String>{};
  final labels = {
    'licence': 'Driving licence checked',
    'vehicle': 'Vehicle and passenger capacity inspected',
    'plate': 'Registration card and physical plate match',
    'references': 'References checked independently'
  };
  final approve = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
          builder: (ctx, set) => AlertDialog(
                  title: const Text('School-run driver review'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(
                        'Registration No. $plate. Check the original card, utilisation type, make, model, colour and seats excluding the driver. Keep owner address, engine number and VIN off the app.'),
                    TextField(
                        decoration: const InputDecoration(labelText: 'Make'),
                        maxLength: 60,
                        onChanged: (v) => set(() => make = v.trim())),
                    TextField(
                        decoration:
                            const InputDecoration(labelText: 'Model / type'),
                        maxLength: 60,
                        onChanged: (v) => set(() => model = v.trim())),
                    TextField(
                        decoration: const InputDecoration(labelText: 'Colour'),
                        maxLength: 40,
                        onChanged: (v) => set(() => colour = v.trim())),
                    TextField(
                        decoration: const InputDecoration(
                            labelText: 'Seats excluding driver'),
                        keyboardType: TextInputType.number,
                        onChanged: (v) => set(() => seats = v)),
                    for (final e in labels.entries)
                      CheckboxListTile(
                          title: Text(e.value),
                          value: selected.contains(e.key),
                          onChanged: (v) => set(() {
                                if (v == true) {
                                  selected.add(e.key);
                                } else {
                                  selected.remove(e.key);
                                }
                              }))
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel')),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Withdraw approval')),
                    FilledButton(
                        onPressed: selected.length == 4 &&
                                make.isNotEmpty &&
                                model.isNotEmpty &&
                                colour.isNotEmpty &&
                                (int.tryParse(seats) ?? 0) > 0 &&
                                (int.tryParse(seats) ?? 0) <= 60
                            ? () => Navigator.pop(ctx, true)
                            : null,
                        child: const Text('Approve driver'))
                  ])));
  if (approve == null || !context.mounted) return;
  if (!approve) {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Stop school arrangements for this driver?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Keep approval')),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Withdraw and stop'))
                ]));
    if (confirm != true) return;
  }
  try {
    await Session.auth.client.rpc('school_driver_review', params: {
      'target': driver,
      'approve': approve,
      'checks': selected.toList(),
      'make': make,
      'model': model,
      'colour': colour,
      'seats': int.tryParse(seats)
    });
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('School-run review saved.')));
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Review could not be saved. Check the driver status and retry.')));
    }
  }
}
