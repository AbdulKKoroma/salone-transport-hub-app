import 'package:flutter/material.dart';
import '../services/device_alerts.dart';
import '../core/session.dart';

class DeviceAlertSetting extends StatefulWidget {
  const DeviceAlertSetting({super.key});
  @override
  State<DeviceAlertSetting> createState() => _DeviceAlertSettingState();
}

class _DeviceAlertSettingState extends State<DeviceAlertSetting> {
  bool enabled = false, busy = true;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      enabled = await DeviceAlerts.owner() ==
          Session.auth.client.auth.currentUser?.id;
    } catch (_) {
      enabled = false;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
      title: const Text('Android ride alerts'),
      subtitle: const Text(
          'Show a private update on this phone when the app is closed.'),
      value: enabled,
      onChanged: busy
          ? null
          : (value) async {
              setState(() => busy = true);
              try {
                if (value) {
                  await DeviceAlerts.enable();
                } else {
                  await DeviceAlerts.disable();
                }
                enabled = value;
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text(
                          'Could not enable delivery. Check Android notification permission and device messaging setup.')));
                }
              } finally {
                if (mounted) setState(() => busy = false);
              }
            });
}
