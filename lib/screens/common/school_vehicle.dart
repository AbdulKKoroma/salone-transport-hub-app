import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../core/session.dart';
import '../../core/app_preferences.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class SchoolVehicle extends StatefulWidget {
  const SchoolVehicle({super.key, required this.leg, required this.driver});
  final int leg;
  final bool driver;
  @override
  State<SchoolVehicle> createState() => _SchoolVehicleState();
}

class _SchoolVehicleState extends State<SchoolVehicle>
    with WidgetsBindingObserver {
  Timer? timer;
  bool sharing = false, busy = false;
  int generation = 0;
  String message = '';
  LatLng? point;
  Future<dynamic> rpc(String op, [double? lat, double? lng]) =>
      Session.auth.client.rpc('school_vehicle_position', params: {
        'target': widget.leg,
        'op': op,
        'latitude': lat,
        'longitude': lng
      });
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!widget.driver) watch();
  }

  void watch() {
    timer?.cancel();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 20), (_) => refresh());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      if (sharing) stop();
      timer?.cancel();
      if (mounted) setState(() => point = null);
    } else if (!widget.driver) {
      watch();
    }
  }

  Future<void> withdraw() async {
    try {
      await rpc('withdraw');
    } catch (_) {/* Server freshness limit covers a disconnected device. */}
  }

  void stop() {
    generation++;
    sharing = false;
    timer?.cancel();
    unawaited(withdraw());
    if (mounted) setState(() => message = 'Sharing stopped.');
  }

  @override
  void dispose() {
    generation++;
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    if (sharing) unawaited(withdraw());
    super.dispose();
  }

  Future<void> publish() async {
    if (busy || !sharing) return;
    busy = true;
    final ticket = generation;
    try {
      if (ModalRoute.of(context)?.isCurrent != true) {
        stop();
        return;
      }
      if (await rpc('can_share') != true || !mounted || generation != ticket) {
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 12)));
      if (!mounted || !sharing || generation != ticket) return;
      await rpc('publish', pos.latitude, pos.longitude);
      if (!mounted || generation != ticket) {
        await withdraw();
        return;
      }
      setState(() => message = 'Driver position shared for this leg.');
    } catch (_) {
      if (mounted && ticket == generation) {
        stop();
        setState(() => message =
            'Sharing unavailable. Check location permission, connection and the leg time.');
      }
    } finally {
      busy = false;
    }
  }

  Future<void> start() async {
    final consent = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Share your driver phone location?'),
                content: const Text(
                    'The guardian and nominated collector can see your recent position during this leg. Keep this screen open. You can stop at any time.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Keep private')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Share for this leg'))
                ]));
    if (!mounted || consent != true) return;
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      if (![LocationPermission.always, LocationPermission.whileInUse]
          .contains(perm)) {
        setState(
            () => message = 'Allow foreground location for the driver phone.');
        return;
      }
      setState(() => sharing = true);
      timer = Timer.periodic(const Duration(seconds: 20), (_) => publish());
      await publish();
    } catch (_) {
      if (mounted) {
        setState(() => message = 'Location is unavailable on this device.');
      }
    }
  }

  Future<void> refresh() async {
    if (busy) return;
    busy = true;
    try {
      final value = await rpc('read');
      if (!mounted) return;
      setState(() {
        point = value == null
            ? null
            : LatLng((value['lat'] as num).toDouble(),
                (value['lng'] as num).toDouble());
        message = value == null
            ? 'No recent driver position.'
            : 'Driver position · ${value['observed_at'].toString().substring(11, 19)}';
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          point = null;
          message = 'Could not refresh the driver position.';
        });
      }
    } finally {
      busy = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Vehicle location')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('LEG-${widget.leg} · Driver phone only'),
        if (widget.driver)
          FilledButton(
              onPressed: sharing ? stop : start,
              child: Text(sharing ? 'Stop sharing' : 'Share vehicle position'))
        else
          TextButton(
              onPressed: refresh, child: const Text('Refresh driver position')),
        Text(message),
        if (point != null) ...[
          Text(
              '${point!.latitude.toStringAsFixed(4)}, ${point!.longitude.toStringAsFixed(4)}'),
          if (!AppPreferences.instance.lowData)
            SizedBox(
                height: 240,
                child: FlutterMap(
                    key: ValueKey(point),
                    options: MapOptions(initialCenter: point!, initialZoom: 15),
                    children: [
                      TileLayer(
                          urlTemplate:
                              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName:
                              'com.example.salone_transport_hub'),
                      MarkerLayer(markers: [
                        Marker(
                            point: point!, child: const Icon(Icons.local_taxi))
                      ]),
                      Align(
                          alignment: Alignment.bottomRight,
                          child: Material(
                              child: TextButton(
                                  onPressed: () => launchUrl(Uri.parse(
                                      'https://www.openstreetmap.org/copyright')),
                                  child: const Text(
                                      '© OpenStreetMap contributors'))))
                    ]))
        ]
      ]));
}
