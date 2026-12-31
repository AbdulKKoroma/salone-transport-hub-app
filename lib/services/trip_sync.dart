import 'device_alerts.dart';
import 'open_alert.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show RealtimeChannel, PostgresChangeEvent, PostgresChangeFilter, PostgresChangeFilterType;
import '../core/app_preferences.dart';
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import '../core/session.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import 'auth_service.dart';

typedef Rows = List<Map<String, dynamic>>;

class TripSync extends WidgetsBindingObserver {
  static final instance = TripSync();
  final messages = GlobalKey<ScaffoldMessengerState>();
  Map<String, Rows> boards = {};
  String? account;
  String? error;
  bool _busy = false;
  bool _again=false;
  RealtimeChannel? _inbox;
  void subscribeInbox(String uid) {
    _inbox=Session.auth.client.channel('private-inbox-$uid').onPostgresChanges(
      event:PostgresChangeEvent.insert,schema:'public',table:'notifications',
      filter:PostgresChangeFilter(type:PostgresChangeFilterType.eq,column:'recipient_id',value:uid),
      callback:(_){if(account==uid){if(_busy){_again=true;}else{refresh();}}}
    ).subscribe();
  }
  Future<void> consumeTap(String uid) async{
    if(!DeviceAlerts.supported)return;
    try{
      final tap=await DeviceAlerts.channel.invokeMapMethod<String,dynamic>('consume');
      if(tap?['owner']==uid && tap?['event'] is int)await openAlert(tap!['event'] as int,uid);
    }catch(_){/* Device alerts are optional. */}
  }
  Timer? _timer;
  bool _foreground = true;
  final _seen = <int>{};
  bool _firstInbox = true;
  String? _catalog;
  bool get faresLoaded => _catalog != null;
  int _fareGeneration = 0;

  DateTime? _lastDeviceSync;
  DateTime? _lastPoll;
  DateTime? _lastFareLoad;
  Duration get _pollInterval {
    final active = boards.values.expand((rows)=>rows).any((r)=>
      ['pending','awaiting_passenger','confirmed'].contains(r['status']));
    if(AppPreferences.instance.lowData)return Duration(seconds:active?18:60);
    return Duration(seconds:active || error!=null ? 6 : 30);
  }

  void start() {
    WidgetsBinding.instance.addObserver(this);
    _timer ??= Timer.periodic(const Duration(seconds: 6), (_) {
      if (_lastPoll == null || DateTime.now().difference(_lastPoll!) >= _pollInterval) refresh();
    });
    refresh();
  }

  void reset() {
    final old=_inbox;
    _inbox=null;
    if(old!=null) unawaited(Session.auth.client.removeChannel(old));
    boards = {};
    account = null;
    error = null;
    _lastDeviceSync=null;
    _seen.clear();
    _firstInbox = true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) refresh();
  }

  Future<void> fares() async {
    final generation = ++_fareGeneration;
    final rows = await Session.auth.client.rpc('published_fares') as List;
    if (generation != _fareGeneration) return;
    _lastFareLoad = DateTime.now();
    final json = jsonEncode(rows);
    if (_catalog == json) return;
    final tariffs = rows.map((r) => Tariff(id: r['id'] as int, mode: r['mode'], from: r['origin'],
      to: r['destination'], type: r['kind'], source: r['source'], fare: (r['amount'] as num?)?.toDouble())).toList();
    AppState.instance.tariffs..clear()..addAll(tariffs);
    _catalog = json;
    AppState.instance.refresh();
  }

  Future<void> refresh() async {
    if (!_foreground || _busy || !AuthService.enabled) return;
    _busy = true;
    _lastPoll = DateTime.now();
    final failed=<String>[];
    try {
      final user = AppState.instance.currentUser;
      final uid = Session.auth.client.auth.currentUser?.id;
      if (uid != account) { reset(); account = uid; if(uid!=null)subscribeInbox(uid); }
      if (uid != null && user != null) {
        if(_lastDeviceSync==null || DateTime.now().difference(_lastDeviceSync!)>=const Duration(hours:1)){
          _lastDeviceSync=DateTime.now();
          unawaited(DeviceAlerts.sync().catchError((_){}));
        }
        unawaited(consumeTap(uid));
        final names = switch (user.role) {
          UserRole.driver => ['incoming','trips','verification','inbox'],
          UserRole.passenger => ['passenger','reports','inbox'],
          UserRole.administrator => ['overview','audit','reports','inbox'],
        };
        final data = await Future.wait(names.map((name) async {
          try {
          if (name=='verification') return await Session.auth.client.from('drivers').select('is_verified').eq('profile_id',uid);
          if (name=='overview') return [Map<String,dynamic>.from(await Session.auth.client.rpc('admin_overview') as Map)];
          if (name=='audit') return await Session.auth.client.from('audit_logs').select('log_id,created_at,action,table_name,record_id,actor_id,details,actor:profiles!audit_logs_actor_id_fkey(full_name)').order('log_id',ascending:false).limit(20);
          final result = switch(name) {
            'inbox'=>await Session.auth.client.rpc('trip_inbox'),
            'reports'=>await Session.auth.client.rpc('live_reports'),
            _=>await Session.auth.client.rpc('trip_board',params:{'board':name}),
          };
          final rows=List<Map<String,dynamic>>.from(result as List);
          if(name=='passenger'||name=='trips'){
            final legacy=rows.where((r)=>r['status']=='confirmed' && r['started_at']==null && !['Private vehicle','Taxi (private hire)'].contains(r['mode'])).toList();
            if(legacy.isNotEmpty){
              final offers=await Session.auth.client.from('ride_offers').select('ride').inFilter('ride',legacy.map((r)=>r['id']).toList()).eq('state','offered');
              final ids=offers.map((o)=>o['ride']).toSet();
              for(final r in legacy){r['legacy_offer']=ids.contains(r['id']);}
            }
          }
          return rows;
          } catch (_) {
            failed.add(name);
            return boards[name] ?? <Map<String,dynamic>>[];
          }
        }));
        if (uid != Session.auth.client.auth.currentUser?.id || user != AppState.instance.currentUser) return;
        boards = Map.fromIterables(names, data);
        final verification = boards['verification'];
        if (verification != null && verification.isNotEmpty) user.verified = verification.first['is_verified'] == true;
        final fresh = data.last.where((n) => !_seen.contains(n['notification_id']) && n['is_read']==false);
        if (!failed.contains('inbox') && !_firstInbox && fresh.isNotEmpty) {
          final event=fresh.first;
          messages.currentState?.showSnackBar(SnackBar(content: Text(event['message'] as String),action:SnackBarAction(label:'Open',onPressed:()=>openAlert(event['notification_id'] as int,uid))));
        }
        _seen.addAll(data.last.map((n)=>n['notification_id'] as int));
        if(!failed.contains('inbox')) _firstInbox = false;
      }
      if (_lastFareLoad == null || DateTime.now().difference(_lastFareLoad!) >= const Duration(minutes:1)) await fares();
      error = failed.isEmpty ? null : 'Could not refresh ${failed.join(', ')}. Tap to retry.';
    } catch (_) {
      error = 'Could not refresh live data. Check your connection and retry.';
    } finally {
      _busy = false;
      if(_again){_again=false;scheduleMicrotask(refresh);}
      AppState.instance.refresh();
    }
  }

  int get unread => (boards['inbox'] ?? []).where((r) => r['is_read']==false).length;

  Future<void> writeFare({Tariff? original, required String mode,required String from,
    required String to,double? amount,bool remove=false}) async {
    if (_catalog == null || (original != null && original.id == null)) throw StateError('Refresh the fare list first.');
    await Session.auth.client.rpc('edit_published_fare',params:{'target':original?.id,'mode':mode,
      'origin':from,'destination':to,'amount':amount,'remove_row':remove});
    await fares();
  }
}
