import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';
import 'notification_service.dart';

const String supabaseUrl = 'https://gdxxbmyfwizzvhyvbzxn.supabase.co';
const String supabaseAnonKey = 'sb_publishable_vIdl8EvXBnq5Wwtbh9iOYQ_wp2iWLWy';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await NotificationService().init();

      if (!Supabase.instance.isInitialized) {
        await Supabase.initialize(
          url: supabaseUrl,
          publishableKey: supabaseAnonKey,
        );
      }

      final client = Supabase.instance.client;

      final sMap = await client.from('dorm_sensors').select().eq('id', 1).maybeSingle();
      final cMap = await client.from('dorm_controls').select().eq('id', 1).maybeSingle();

      if (sMap != null && cMap != null) {
        final gasAlert = sMap['gas_alert'] as bool? ?? false;
        final gasLevel = (sMap['gas_level'] as num?)?.toInt() ?? 0;
        final doorOpen = sMap['door_open'] as bool? ?? false;
        final motionDetected = sMap['motion_detected'] as bool? ?? false;
        final securityMode = cMap['security_mode']?.toString() ?? 'home';

        if (gasAlert) {
          await NotificationService().showNotification(
            id: 201,
            title: 'BACKGROUND ALERT: Gas/Smoke Detected!',
            body: 'Air quality level is high ($gasLevel PPM). Evacuate immediately.',
          );
        }

        bool isIntrusion = (securityMode == 'away' && (doorOpen || motionDetected)) ||
            (securityMode == 'sleep' && doorOpen);

        if (isIntrusion) {
          await NotificationService().showNotification(
            id: 202,
            title: 'BACKGROUND ALERT: Security Breach!',
            body: doorOpen ? 'Door opened while system was armed!' : 'Motion detected inside while Away!',
          );
        }
      }
    } catch (e) {
      debugPrint('Background task error: $e');
    }
    return Future.value(true);
  });
}
