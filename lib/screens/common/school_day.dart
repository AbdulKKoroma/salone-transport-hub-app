import 'package:flutter/material.dart';

class SchoolDay extends StatefulWidget {
  const SchoolDay({super.key});
  @override
  State<SchoolDay> createState() => _SchoolDayState();
}

class _SchoolDayState extends State<SchoolDay> {
  static const steps = [
    ('07:20', 'Driver', 'On the way to the morning pickup'),
    ('07:30', 'Driver', 'Arrived at the pickup landmark'),
    ('07:32', 'Guardian', 'Confirm both children are with the assigned driver'),
    ('07:48', 'Driver', 'Arrived at school'),
    (
      '07:50',
      'School collector',
      'Confirm both children were received at school'
    ),
    ('15:10', 'Driver', 'Arrived for afternoon pickup'),
    ('15:12', 'School collector', 'Confirm afternoon handover to the driver'),
    ('15:32', 'Driver', 'Arrived at the home landmark'),
    ('15:34', 'Guardian', 'Confirm both children arrived home safely'),
  ];
  int completed = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('School-run walkthrough')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('One school day',
            style: Theme.of(context).textTheme.headlineSmall),
        const Text(
            'Fictional family · Mari and Sorie · Monday\nHome → school → home, with the same driver. This walkthrough uses sample times and stays on this device.'),
        const SizedBox(height: 12),
        if (completed < steps.length)
          FilledButton(
              onPressed: () => setState(() => completed++),
              child: Text('${steps[completed].$2}: ${steps[completed].$3}'))
        else
          const Text('Both handovers completed in the walkthrough.'),
        for (final step in steps.take(completed))
          ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text(step.$3),
              subtitle: Text('${step.$1} · ${step.$2}')),
        TextButton(
            onPressed:
                completed == 0 ? null : () => setState(() => completed = 0),
            child: const Text('Replay from morning pickup')),
      ]));
}
