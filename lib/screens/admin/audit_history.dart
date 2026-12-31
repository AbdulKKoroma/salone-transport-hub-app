import 'package:flutter/material.dart';
import '../../core/session.dart';
import 'activity_detail.dart';

class AuditHistory extends StatefulWidget {
  const AuditHistory({super.key});
  @override
  State<AuditHistory> createState() => _AuditHistoryState();
}

class _AuditHistoryState extends State<AuditHistory> {
  final rows = <Map<String, dynamic>>[];
  bool busy = false, finished = false;
  String? problem;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy || finished) return;
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      var q = Session.auth.client.from('audit_logs').select(
          'log_id,created_at,action,table_name,record_id,actor_id,details,actor:profiles!audit_logs_actor_id_fkey(full_name)');
      if (rows.isNotEmpty) q = q.lt('log_id', rows.last['log_id']);
      final page = await q.order('log_id', ascending: false).limit(25);
      rows.addAll(page);
      finished = page.length < 25;
    } catch (_) {
      problem = 'Could not load activity. Try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Audit history')),
      body: SafeArea(
          child: ListView.builder(
              itemCount: rows.length + 1,
              itemBuilder: (ctx, i) {
                if (i == rows.length) {
                  return busy
                      ? const Center(child: CircularProgressIndicator())
                      : finished
                          ? ListTile(
                              title: Text(rows.isEmpty
                                  ? 'No audit records yet'
                                  : 'End of activity'))
                          : TextButton(
                              onPressed: load,
                              child: Text(problem ?? 'Load earlier activity'));
                }
                final r = rows[i];
                return ListTile(
                    title: Text("${r['action']} · ${r['table_name']}"),
                    subtitle: Text(
                        "${r['actor']?['full_name'] ?? 'System or former account'} · ${r['created_at']}"),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                        ctx,
                        MaterialPageRoute<void>(
                            builder: (_) => ActivityDetail(entry: r))));
              })));
}
