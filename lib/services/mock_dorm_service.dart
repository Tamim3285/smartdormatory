import 'dart:async';
import 'dart:math';

import '../models/dorm_log.dart';
import '../models/dorm_sensor_data.dart';
import 'dorm_service_interface.dart';

class MockDormService implements IDormService {
  final _dataController = StreamController<DormData>.broadcast();
  final _logsController = StreamController<List<DormLog>>.broadcast();

  DormData _currentData = DormData.initial();
  final List<DormLog> _logs = [];
  Timer? _timer;

  MockDormService() {
    _startMockUpdates();
  }

  @override
  Stream<DormData> get dormDataStream => _dataController.stream;

  @override
  Stream<List<DormLog>> get dormLogsStream => _logsController.stream;

  void _startMockUpdates() {
    final random = Random();
    _timer = Timer.periodic(const Duration(seconds: 4), (timer) {
      final oldSensors = _currentData.sensors;

      bool gasAlert = _currentData.sensors.gasAlert;
      bool doorOpen = _currentData.sensors.doorOpen;
      bool motionDetected = _currentData.sensors.motionDetected;

      // Random small fluctuations
      final newSensors = DormSensorData(
        temperature: 20.0 + random.nextDouble() * 8.0,
        humidity: 45.0 + random.nextDouble() * 25.0,
        gasLevel: gasAlert ? 450 + random.nextInt(100) : 120 + random.nextInt(40),
        gasAlert: gasAlert,
        doorOpen: doorOpen,
        motionDetected: motionDetected,
        occupied: _currentData.sensors.occupied,
        buzzerActive: gasAlert || (doorOpen && _currentData.controls.securityMode == 'away'),
        lastUpdated: DateTime.now(),
      );

      _currentData = DormData(
        sensors: newSensors,
        controls: _currentData.controls,
      );

      _dataController.add(_currentData);

      // Add mock logs based on changes
      if (!oldSensors.doorOpen && newSensors.doorOpen) {
        _addLog('door', 'Door opened');
      }
      if (!oldSensors.motionDetected && newSensors.motionDetected) {
        _addLog('motion', 'Motion detected');
      }
      if (!oldSensors.gasAlert && newSensors.gasAlert) {
        _addLog('gas', 'High gas level detected!');
      }
    });

    // Initial data
    _dataController.add(_currentData);
    _logsController.add(_logs);
  }

  void _addLog(String type, String message) {
    _logs.insert(0, DormLog(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: type,
      message: message,
      timestamp: DateTime.now(),
    ));
    _logsController.add(_logs);
  }

  @override
  Future<void> updateSecurityMode(String mode) async {
    _currentData = DormData(
      sensors: _currentData.sensors,
      controls: DormControlData(
        securityMode: mode,
        muteBuzzer: _currentData.controls.muteBuzzer,
      ),
    );
    _dataController.add(_currentData);
    _addLog('system', 'Security mode changed to $mode');
  }

  @override
  Future<void> muteBuzzer() async {
    _currentData = DormData(
      sensors: _currentData.sensors,
      controls: DormControlData(
        securityMode: _currentData.controls.securityMode,
        muteBuzzer: true,
      ),
    );
    _dataController.add(_currentData);
    _addLog('system', 'Buzzer muted remotely');
  }

  @override
  Future<void> toggleDoorState(bool currentOpen) async {
    final newState = !currentOpen;
    _currentData = DormData(
      sensors: DormSensorData(
        temperature: _currentData.sensors.temperature,
        humidity: _currentData.sensors.humidity,
        gasLevel: _currentData.sensors.gasLevel,
        gasAlert: _currentData.sensors.gasAlert,
        doorOpen: newState,
        motionDetected: _currentData.sensors.motionDetected,
        occupied: _currentData.sensors.occupied,
        buzzerActive: _currentData.sensors.gasAlert || (newState && _currentData.controls.securityMode == 'away'),
        lastUpdated: DateTime.now(),
      ),
      controls: _currentData.controls,
    );
    _dataController.add(_currentData);
    _addLog('door', newState ? 'Door opened (Manual Switch)' : 'Door closed (Manual Switch)');
  }

  @override
  Future<void> toggleMotionState(bool currentMotion) async {
    final newState = !currentMotion;
    _currentData = DormData(
      sensors: DormSensorData(
        temperature: _currentData.sensors.temperature,
        humidity: _currentData.sensors.humidity,
        gasLevel: _currentData.sensors.gasLevel,
        gasAlert: _currentData.sensors.gasAlert,
        doorOpen: _currentData.sensors.doorOpen,
        motionDetected: newState,
        occupied: _currentData.sensors.occupied,
        buzzerActive: _currentData.sensors.buzzerActive,
        lastUpdated: DateTime.now(),
      ),
      controls: _currentData.controls,
    );
    _dataController.add(_currentData);
    _addLog('motion', newState ? 'Motion detected (Simulated)' : 'Motion cleared');
  }

  @override
  Future<void> toggleGasAlert(bool currentAlert) async {
    final newState = !currentAlert;
    _currentData = DormData(
      sensors: DormSensorData(
        temperature: _currentData.sensors.temperature,
        humidity: _currentData.sensors.humidity,
        gasLevel: newState ? 520 : 120,
        gasAlert: newState,
        doorOpen: _currentData.sensors.doorOpen,
        motionDetected: _currentData.sensors.motionDetected,
        occupied: _currentData.sensors.occupied,
        buzzerActive: newState,
        lastUpdated: DateTime.now(),
      ),
      controls: _currentData.controls,
    );
    _dataController.add(_currentData);
    _addLog('gas', newState ? 'CRITICAL: Gas alert triggered!' : 'Gas alert cleared');
  }

  @override
  Future<void> toggleOccupied(bool currentOccupied) async {
    final newState = !currentOccupied;
    _currentData = DormData(
      sensors: DormSensorData(
        temperature: _currentData.sensors.temperature,
        humidity: _currentData.sensors.humidity,
        gasLevel: _currentData.sensors.gasLevel,
        gasAlert: _currentData.sensors.gasAlert,
        doorOpen: _currentData.sensors.doorOpen,
        motionDetected: _currentData.sensors.motionDetected,
        occupied: newState,
        buzzerActive: _currentData.sensors.buzzerActive,
        lastUpdated: DateTime.now(),
      ),
      controls: _currentData.controls,
    );
    _dataController.add(_currentData);
    _addLog('system', newState ? 'Room marked as Occupied' : 'Room marked as Empty');
  }

  void dispose() {
    _timer?.cancel();
    _dataController.close();
    _logsController.close();
  }
}
