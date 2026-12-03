import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'config/app_config.dart';
import 'data/app_store.dart';
import 'data/local_repository.dart';
import 'data/repository.dart';
import 'data/supabase_repository.dart';
import 'screens/auth/splash_screen.dart';
import 'services/reminder_notifications.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final RvpaRepository repo;
  if (AppConfig.useSupabase) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
    repo = SupabaseRepository(Supabase.instance.client);
  } else {
    // Tanpa SUPABASE_URL dan SUPABASE_ANON_KEY: mode demo dengan data contoh.
    repo = LocalRepository();
  }
  store = AppStore(repo);

  runApp(const RvpaApp());
}

class RvpaApp extends StatelessWidget {
  const RvpaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RVPA',
      // Dipakai untuk menampilkan alarm di dalam aplikasi (web).
      scaffoldMessengerKey: ReminderNotifications.instance.messengerKey,
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: const SplashScreen(),
      builder: (context, child) => ColoredBox(
        color: const Color(0xFFEDE7EA),
        child: child,
      ),
    );
  }
}
