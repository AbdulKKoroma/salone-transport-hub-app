import 'services/trip_sync.dart';
import 'services/open_alert.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/app_preferences.dart';
import 'core/app_router.dart';
import 'core/app_routes.dart';
import 'core/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await AppPreferences.instance.loadNetworkPreference();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  final origin=Uri.tryParse(url);
  if(kReleaseMode && (origin?.scheme!='https' || origin?.host.isEmpty!=false ||
      !key.startsWith('sb_publishable_') || (kIsWeb && Uri.base.scheme!='https'))) {
    runApp(const MaterialApp(home:Scaffold(body:SafeArea(child:Center(child:Text('Salone Hub needs an HTTPS connection and a configured public project.'))))));
    return;
  }
  if (url.isNotEmpty && key.isNotEmpty) {
    await Supabase.initialize(url: url, publishableKey: key);
    TripSync.instance.start();
  }

  runApp(const SaloneTransportHubApp());
}

class SaloneTransportHubApp extends StatelessWidget {
  const SaloneTransportHubApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppPreferences.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'Salone Transport Hub',
          navigatorKey: alertNavigator,
          scaffoldMessengerKey: TripSync.instance.messages,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(),
          initialRoute: AppRoutes.splash,
          onGenerateRoute: AppRouter.generate,
        );
      },
    );
  }
}