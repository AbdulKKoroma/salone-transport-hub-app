import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../core/session.dart';

class DeviceAlerts {
  static const channel = MethodChannel('salone/device_alerts');
  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static Future<String?> owner() => channel.invokeMethod<String>('owner');
  static Future<void> enable() async {
    final uid = Session.auth.client.auth.currentUser?.id;
    if (uid == null) throw StateError('Sign in first.');
    final token = await channel.invokeMethod<String>('enable');
    if (token == null || uid != Session.auth.client.auth.currentUser?.id) {
      return;
    }
    await Session.auth.client
        .rpc('register_device_alert', params: {'device_token': token});
    if (uid == Session.auth.client.auth.currentUser?.id) {
      await channel.invokeMethod('enabled', uid);
    }
  }

  static Future<void> sync() async {
    if (!supported) return;
    final uid = Session.auth.client.auth.currentUser?.id;
    if (uid == null || await owner() != uid) return;
    final token = await channel.invokeMethod<String>('refreshToken');
    if (token != null && uid == Session.auth.client.auth.currentUser?.id) {
      await Session.auth.client
          .rpc('register_device_alert', params: {'device_token': token});
    }
  }

  static Future<void> disable() async {
    if (!supported) return;
    try {
      if (await owner() == null) return;
    } on MissingPluginException {
      return;
    }
    await channel.invokeMethod('disable');
    try {
      final token = await channel.invokeMethod<String>('refreshToken');
      if (token != null) {
        await Session.auth.client
            .rpc('disable_device_alert', params: {'device_token': token});
      }
    } catch (_) {
      /* The device suppresses delivery immediately, even offline. */
    }
  }
}
