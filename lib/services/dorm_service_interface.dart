import '../models/dorm_log.dart';
import '../models/dorm_sensor_data.dart';

abstract class IDormService {
  Stream<DormData> get dormDataStream;
  Stream<List<DormLog>> get dormLogsStream;
  Future<void> updateSecurityMode(String mode);
  Future<void> muteBuzzer();
  Future<void> toggleDoorState(bool currentOpen);
  Future<void> toggleMotionState(bool currentMotion);
  Future<void> toggleGasAlert(bool currentAlert);
  Future<void> toggleOccupied(bool currentOccupied);
}
