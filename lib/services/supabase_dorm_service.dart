import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/dorm_log.dart';
import '../models/dorm_sensor_data.dart';
import 'dorm_service_interface.dart';
import 'notification_service.dart';

class SupabaseDormService implements IDormService {
  final SupabaseClient _client = Supabase.instance.client;

  final _dataController = StreamController<DormData>.broadcast();
  final _logsController = StreamController<List<DormLog>>.broadcast();

  DormData _currentData = DormData.initial();
  Timer? _pollingTimer;
  StreamSubscription? _realtimeSensorSub;
  StreamSubscription? _realtimeControlSub;
  StreamSubscription? _realtimeLogsSub;

  // Track previous alert state to trigger notifications once
  bool _prevGasAlert = false;
  bool _prevIntrusionAlert = false;

  SupabaseDormService() {
    _initAndStartSync();
  }

  Future<void> _initAndStartSync() async {
    await _ensureInitialData();
    await fetchLatestFromDatabase();

    _pollingTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      fetchLatestFromDatabase();
      fetchLogsFromDatabase();
    });

    _listenToRealtimeStreams();
  }

  Future<void> _ensureInitialData() async {
    try {
      final existingSensor = await _client.from('dorm_sensors').select().eq('id', 1).maybeSingle();
      if (existingSensor == null) {
        await _client.from('dorm_sensors').insert({
          'id': 1,
          'temperature': 24.5,
          'humidity': 55.0,
          'gas_level': 180,
          'gas_alert': false,
          'door_open': false,
          'motion_detected': false,
          'occupied': true,
          'buzzer_active': false,
          'last_updated': DateTime.now().toIso8601String(),
        });
      }

      final existingControl = await _client.from('dorm_controls').select().eq('id', 1).maybeSingle();
      if (existingControl == null) {
        await _client.from('dorm_controls').insert({
          'id': 1,
          'security_mode': 'home',
          'mute_buzzer': false,
          'updated_at': DateTime.now().toIso8601String(),
        });
      }
    } catch (e) {
      debugPrint('Supabase initial seed error: $e');
    }
  }

  Future<void> fetchLatestFromDatabase() async {
    try {
      final sMap = await _client.from('dorm_sensors').select().eq('id', 1).maybeSingle();
      final cMap = await _client.from('dorm_controls').select().eq('id', 1).maybeSingle();

      if (sMap != null || cMap != null) {
        final sensors = DormSensorData(
          temperature: (sMap?['temperature'] as num?)?.toDouble() ?? _currentData.sensors.temperature,
          humidity: (sMap?['humidity'] as num?)?.toDouble() ?? _currentData.sensors.humidity,
          gasLevel: (sMap?['gas_level'] as num?)?.toInt() ?? _currentData.sensors.gasLevel,
          gasAlert: sMap?['gas_alert'] as bool? ?? _currentData.sensors.gasAlert,
          doorOpen: sMap?['door_open'] as bool? ?? _currentData.sensors.doorOpen,
          motionDetected: sMap?['motion_detected'] as bool? ?? _currentData.sensors.motionDetected,
          occupied: sMap?['occupied'] as bool? ?? _currentData.sensors.occupied,
          buzzerActive: sMap?['buzzer_active'] as bool? ?? _currentData.sensors.buzzerActive,
          lastUpdated: DateTime.tryParse(sMap?['last_updated']?.toString() ?? '') ?? DateTime.now(),
        );

        final controls = DormControlData(
          securityMode: cMap?['security_mode']?.toString() ?? _currentData.controls.securityMode,
          muteBuzzer: cMap?['mute_buzzer'] as bool? ?? _currentData.controls.muteBuzzer,
        );

        _currentData = DormData(sensors: sensors, controls: controls);
        _dataController.add(_currentData);

        // Check for push notifications
        _evaluatePushNotifications(sensors, controls);

        // Auto-reset muteBuzzer when no threat is active
        _autoResetMuteBuzzer(sensors, controls);
      }
    } catch (e) {
      debugPrint('Error fetching latest from database: $e');
    }
  }

  void _evaluatePushNotifications(DormSensorData sensors, DormControlData controls) {
    // 1. Gas Alert Push Notification
    if (sensors.gasAlert && !_prevGasAlert) {
      NotificationService().showNotification(
        id: 101,
        title: 'DANGER: Gas/Smoke Alert!',
        body: 'MQ-2 air quality reading high (${sensors.gasLevel} PPM). Evacuate immediately.',
      );
    }
    _prevGasAlert = sensors.gasAlert;

    // 2. Intrusion Push Notification
    bool isIntrusion = (controls.securityMode == 'away' && (sensors.doorOpen || sensors.motionDetected)) ||
        (controls.securityMode == 'sleep' && sensors.doorOpen);

    if (isIntrusion && !_prevIntrusionAlert) {
      NotificationService().showNotification(
        id: 102,
        title: 'SECURITY ALERT: Intrusion Detected!',
        body: sensors.doorOpen ? 'Door opened while system was armed!' : 'Motion detected inside room while Away!',
      );
    }
    _prevIntrusionAlert = isIntrusion;
  }

  /// Auto-reset muteBuzzer in Supabase when all alerts clear
  Future<void> _autoResetMuteBuzzer(DormSensorData sensors, DormControlData controls) async {
    bool hasActiveAlert = sensors.gasAlert ||
        (controls.securityMode == 'away' && (sensors.doorOpen || sensors.motionDetected)) ||
        (controls.securityMode == 'sleep' && sensors.doorOpen);

    if (!hasActiveAlert && controls.muteBuzzer) {
      try {
        await _client.from('dorm_controls').update({
          'mute_buzzer': false,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('id', 1);
      } catch (e) {
        debugPrint('Error auto-resetting muteBuzzer: $e');
      }
    }
  }

  Future<void> fetchLogsFromDatabase() async {
    try {
      final logsData = await _client
          .from('dorm_logs')
          .select()
          .order('created_at', ascending: false)
          .limit(50);

      final logs = (logsData as List).map((map) {
        return DormLog(
          id: map['id'].toString(),
          type: map['type']?.toString() ?? 'system',
          message: map['message']?.toString() ?? '',
          timestamp: DateTime.tryParse(map['created_at']?.toString() ?? '') ?? DateTime.now(),
        );
      }).toList();

      _logsController.add(logs);
    } catch (e) {
      debugPrint('Error fetching logs: $e');
    }
  }

  void _listenToRealtimeStreams() {
    try {
      _realtimeSensorSub = _client
          .from('dorm_sensors')
          .stream(primaryKey: ['id'])
          .eq('id', 1)
          .listen((data) {
            if (data.isNotEmpty) {
              fetchLatestFromDatabase();
            }
          }, onError: (e) => debugPrint('Realtime sensor error: $e'));

      _realtimeControlSub = _client
          .from('dorm_controls')
          .stream(primaryKey: ['id'])
          .eq('id', 1)
          .listen((data) {
            if (data.isNotEmpty) {
              fetchLatestFromDatabase();
            }
          }, onError: (e) => debugPrint('Realtime control error: $e'));

      _realtimeLogsSub = _client
          .from('dorm_logs')
          .stream(primaryKey: ['id'])
          .order('created_at', ascending: false)
          .listen((data) {
            fetchLogsFromDatabase();
          }, onError: (e) => debugPrint('Realtime logs error: $e'));
    } catch (e) {
      debugPrint('Realtime setup error: $e');
    }
  }

  @override
  Stream<DormData> get dormDataStream => _dataController.stream;

  @override
  Stream<List<DormLog>> get dormLogsStream => _logsController.stream;

  @override
  Future<void> updateSecurityMode(String mode) async {
    try {
      // Re-arm mute_buzzer when security mode is changed
      await _client.from('dorm_controls').update({
        'security_mode': mode,
        'mute_buzzer': false,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', 1);

      await addLog('system', 'Security mode changed to $mode');
      await fetchLatestFromDatabase();
    } catch (e) {
      debugPrint('Error updating security mode: $e');
    }
  }

  @override
  Future<void> muteBuzzer() async {
    try {
      await _client.from('dorm_controls').update({
        'mute_buzzer': true,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', 1);

      await _client.from('dorm_sensors').update({
        'buzzer_active': false,
        'last_updated': DateTime.now().toIso8601String(),
      }).eq('id', 1);

      await addLog('system', 'Buzzer muted remotely');
      await fetchLatestFromDatabase();
    } catch (e) {
      debugPrint('Error muting buzzer: $e');
    }
  }

  @override
  Future<void> toggleDoorState(bool currentOpen) async {
    final newState = !currentOpen;
    try {
      await _client.from('dorm_sensors').update({
        'door_open': newState,
        'last_updated': DateTime.now().toIso8601String(),
      }).eq('id', 1);

      await addLog('door', newState ? 'Door opened (Remote Toggle)' : 'Door closed (Remote Toggle)');
      await fetchLatestFromDatabase();
    } catch (e) {
      debugPrint('Error toggling door state: $e');
    }
  }

  @override
  Future<void> toggleMotionState(bool currentMotion) async {
    final newState = !currentMotion;
    try {
      await _client.from('dorm_sensors').update({
        'motion_detected': newState,
        'last_updated': DateTime.now().toIso8601String(),
      }).eq('id', 1);

      await addLog('motion', newState ? 'Motion detected (Remote Toggle)' : 'Motion cleared (Remote Toggle)');
      await fetchLatestFromDatabase();
    } catch (e) {
      debugPrint('Error toggling motion state: $e');
    }
  }

  @override
  Future<void> toggleGasAlert(bool currentAlert) async {
    final newState = !currentAlert;
    try {
      await _client.from('dorm_sensors').update({
        'gas_alert': newState,
        'gas_level': newState ? 480 : 130,
        'buzzer_active': newState,
        'last_updated': DateTime.now().toIso8601String(),
      }).eq('id', 1);

      await addLog('gas', newState ? 'CRITICAL: Gas alert triggered!' : 'Gas alert cleared');
      await fetchLatestFromDatabase();
    } catch (e) {
      debugPrint('Error toggling gas alert: $e');
    }
  }

  @override
  Future<void> toggleOccupied(bool currentOccupied) async {
    final newState = !currentOccupied;
    try {
      await _client.from('dorm_sensors').update({
        'occupied': newState,
        'last_updated': DateTime.now().toIso8601String(),
      }).eq('id', 1);

      await addLog('system', newState ? 'Room marked as Occupied' : 'Room marked as Empty');
      await fetchLatestFromDatabase();
    } catch (e) {
      debugPrint('Error toggling occupied: $e');
    }
  }

  Future<void> addLog(String type, String message) async {
    try {
      await _client.from('dorm_logs').insert({
        'type': type,
        'message': message,
        'created_at': DateTime.now().toIso8601String(),
      });
      await fetchLogsFromDatabase();
    } catch (e) {
      debugPrint('Error adding log: $e');
    }
  }

  void dispose() {
    _pollingTimer?.cancel();
    _realtimeSensorSub?.cancel();
    _realtimeControlSub?.cancel();
    _realtimeLogsSub?.cancel();
    _dataController.close();
    _logsController.close();
  }
}
