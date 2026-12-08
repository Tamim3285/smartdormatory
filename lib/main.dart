import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';
import 'screens/main_screen.dart';
import 'services/mock_dorm_service.dart';
import 'services/supabase_dorm_service.dart';
import 'services/dorm_service_interface.dart';
import 'services/notification_service.dart';
import 'services/background_service.dart';

// Your Supabase Project Credentials
const String supabaseUrl = 'https://gdxxbmyfwizzvhyvbzxn.supabase.co';
const String supabaseAnonKey = 'sb_publishable_vIdl8EvXBnq5Wwtbh9iOYQ_wp2iWLWy';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Initialize Local Notifications Service
  await NotificationService().init();

  // 2. Initialize WorkManager Background Monitoring Service (for closed app alerts)
  try {
    await Workmanager().initialize(
      callbackDispatcher,
    );
    await Workmanager().registerPeriodicTask(
      "dorm_security_check",
      "dorm_security_check_task",
      frequency: const Duration(minutes: 15),
    );
  } catch (e) {
    debugPrint('Workmanager init error: $e');
  }

  IDormService dormService;

  if (supabaseAnonKey.isNotEmpty && supabaseAnonKey != 'YOUR_SUPABASE_ANON_KEY') {
    try {
      await Supabase.initialize(
        url: supabaseUrl,
        publishableKey: supabaseAnonKey,
      );
      dormService = SupabaseDormService();
    } catch (e) {
      debugPrint('Supabase initialization failed: $e. Falling back to Mock service.');
      dormService = MockDormService();
    }
  } else {
    dormService = MockDormService();
  }

  runApp(SmartDormApp(dormService: dormService));
}

class SmartDormApp extends StatelessWidget {
  final IDormService dormService;

  const SmartDormApp({super.key, required this.dormService});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Smart Dormitory',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
      ),
      themeMode: ThemeMode.system,
      home: MainScreen(service: dormService),
    );
  }
}
