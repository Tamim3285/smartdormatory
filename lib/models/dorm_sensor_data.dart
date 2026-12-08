class DormSensorData {
  final double temperature;
  final double humidity;
  final int gasLevel;
  final bool gasAlert;
  final bool doorOpen;
  final bool motionDetected;
  final bool occupied;
  final bool buzzerActive;
  final DateTime lastUpdated;

  DormSensorData({
    required this.temperature,
    required this.humidity,
    required this.gasLevel,
    required this.gasAlert,
    required this.doorOpen,
    required this.motionDetected,
    required this.occupied,
    required this.buzzerActive,
    required this.lastUpdated,
  });

  factory DormSensorData.initial() {
    return DormSensorData(
      temperature: 24.5,
      humidity: 55.0,
      gasLevel: 180,
      gasAlert: false,
      doorOpen: false,
      motionDetected: false,
      occupied: true,
      buzzerActive: false,
      lastUpdated: DateTime.now(),
    );
  }
}

class DormControlData {
  final String securityMode;
  final bool muteBuzzer;

  DormControlData({
    required this.securityMode,
    required this.muteBuzzer,
  });

  factory DormControlData.initial() {
    return DormControlData(
      securityMode: 'home',
      muteBuzzer: false,
    );
  }
}

class DormData {
  final DormSensorData sensors;
  final DormControlData controls;

  DormData({
    required this.sensors,
    required this.controls,
  });

  factory DormData.initial() {
    return DormData(
      sensors: DormSensorData.initial(),
      controls: DormControlData.initial(),
    );
  }
}
