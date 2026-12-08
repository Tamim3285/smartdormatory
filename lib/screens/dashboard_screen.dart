import 'package:material_ui/material_ui.dart';
import '../models/dorm_sensor_data.dart';
import '../services/dorm_service_interface.dart';
import '../widgets/security_mode_selector.dart';

class DashboardScreen extends StatelessWidget {
  final IDormService service;

  const DashboardScreen({super.key, required this.service});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DormData>(
      stream: service.dormDataStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: Colors.red),
                const SizedBox(height: 12),
                Text('Connection Error', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('${snapshot.error}', style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          );
        }

        final data = snapshot.data ?? DormData.initial();
        final sensors = data.sensors;
        final controls = data.controls;

        return RefreshIndicator(
          onRefresh: () async {
            // Trigger stream refresh
          },
          child: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              // Live Sync Status Header
              _buildLiveStatusHeader(context, sensors),
              const SizedBox(height: 12),

              // Safety Alert Banner
              _buildSafetyBanner(context, sensors, controls),
              const SizedBox(height: 16),

              // Emergency Mute Button
              if (sensors.buzzerActive && !controls.muteBuzzer) ...[
                ElevatedButton.icon(
                  onPressed: () => _confirmMuteBuzzer(context),
                  icon: const Icon(Icons.volume_off),
                  label: const Text('MUTE ACTIVE BUZZER'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    elevation: 4,
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // 6 Primary Metric Cards
              GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildInteractiveCard(
                    context,
                    title: 'Temperature',
                    value: '${sensors.temperature.toStringAsFixed(1)}°C',
                    statusText: sensors.temperature > 30 ? 'Hot' : 'Normal',
                    icon: Icons.thermostat,
                    color: sensors.temperature > 30 ? Colors.deepOrange : Colors.orange,
                  ),
                  _buildInteractiveCard(
                    context,
                    title: 'Humidity',
                    value: '${sensors.humidity.toStringAsFixed(1)}%',
                    statusText: sensors.humidity > 65 ? 'High (Mold Risk)' : 'Optimal',
                    icon: Icons.water_drop,
                    color: sensors.humidity > 65 ? Colors.amber : Colors.blue,
                  ),
                  _buildInteractiveCard(
                    context,
                    title: 'Air Quality (MQ-2)',
                    value: '${sensors.gasLevel} PPM',
                    statusText: sensors.gasAlert ? 'DANGER' : 'Safe',
                    icon: Icons.air,
                    color: sensors.gasAlert ? Colors.red : Colors.green,
                    onTap: () => service.toggleGasAlert(sensors.gasAlert),
                  ),
                  _buildInteractiveCard(
                    context,
                    title: 'Door Sensor',
                    value: sensors.doorOpen ? 'OPEN' : 'CLOSED',
                    statusText: 'Tap to toggle',
                    icon: sensors.doorOpen ? Icons.door_front_door_outlined : Icons.door_front_door,
                    color: sensors.doorOpen ? Colors.amber : Colors.green,
                    onTap: () => service.toggleDoorState(sensors.doorOpen),
                  ),
                  _buildInteractiveCard(
                    context,
                    title: 'Occupancy',
                    value: sensors.occupied ? 'Occupied' : 'Empty',
                    statusText: 'Tap to toggle',
                    icon: Icons.person,
                    color: sensors.occupied ? Colors.purple : Colors.grey,
                    onTap: () => service.toggleOccupied(sensors.occupied),
                  ),
                  _buildInteractiveCard(
                    context,
                    title: 'Motion (PIR)',
                    value: sensors.motionDetected ? 'DETECTED' : 'Clear',
                    statusText: 'Tap to trigger',
                    icon: Icons.directions_run,
                    color: sensors.motionDetected ? Colors.redAccent : Colors.green,
                    onTap: () => service.toggleMotionState(sensors.motionDetected),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Security Mode Selector
              SecurityModeSelector(
                currentMode: controls.securityMode,
                onModeChanged: service.updateSecurityMode,
              ),
              const SizedBox(height: 16),

              // Interactive Testing Panel
              _buildRealtimeTestPanel(context, sensors),
            ],
          ),
        );
      },
    );
  }

  Widget _buildLiveStatusHeader(BuildContext context, DormSensorData sensors) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: Colors.greenAccent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              'Realtime Stream Active',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.grey),
            ),
          ],
        ),
        Text(
          'Updated ${sensors.lastUpdated.hour.toString().padLeft(2, '0')}:${sensors.lastUpdated.minute.toString().padLeft(2, '0')}:${sensors.lastUpdated.second.toString().padLeft(2, '0')}',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.grey),
        ),
      ],
    );
  }

  Widget _buildSafetyBanner(BuildContext context, DormSensorData sensors, DormControlData controls) {
    Color bgColor = Colors.green.withValues(alpha: 0.15);
    Color borderAndIconColor = Colors.green;
    String title = 'ALL SYSTEMS SAFE';
    String message = 'Room monitoring active. No security or gas threats detected.';
    IconData icon = Icons.shield_outlined;

    bool isIntrusion = (controls.securityMode == 'away' && (sensors.doorOpen || sensors.motionDetected));

    if (sensors.gasAlert) {
      bgColor = Colors.red.withValues(alpha: 0.2);
      borderAndIconColor = Colors.red;
      title = 'EMERGENCY: GAS / SMOKE DETECTED';
      message = 'MQ-2 sensor level high (${sensors.gasLevel} PPM)! Evacuate immediately.';
      icon = Icons.warning_amber_rounded;
    } else if (isIntrusion) {
      bgColor = Colors.deepOrange.withValues(alpha: 0.2);
      borderAndIconColor = Colors.deepOrange;
      title = 'SECURITY ALERT: INTRUSION DETECTED';
      message = sensors.doorOpen ? 'Door opened while in Away Mode!' : 'Motion detected inside while Away!';
      icon = Icons.gpp_bad;
    } else if (sensors.doorOpen) {
      bgColor = Colors.amber.withValues(alpha: 0.2);
      borderAndIconColor = Colors.amber.shade800;
      title = 'WARNING: DOOR LEFT OPEN';
      message = 'Magnetic door switch reports door is unlocked/open.';
      icon = Icons.door_sliding_outlined;
    } else if (sensors.humidity > 65.0) {
      bgColor = Colors.amber.withValues(alpha: 0.2);
      borderAndIconColor = Colors.amber.shade800;
      title = 'MOLD RISK WARNING';
      message = 'Humidity is ${sensors.humidity.toStringAsFixed(1)}% (> 65%). Ensure ventilation.';
      icon = Icons.water_damage_outlined;
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderAndIconColor.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Row(
        children: [
          Icon(icon, size: 36, color: borderAndIconColor),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: borderAndIconColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInteractiveCard(
    BuildContext context, {
    required String title,
    required String value,
    required String statusText,
    required IconData icon,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.3)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, size: 28, color: color),
                  if (onTap != null)
                    Icon(Icons.touch_app, size: 16, color: Colors.grey.withValues(alpha: 0.6)),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRealtimeTestPanel(BuildContext context, DormSensorData sensors) {
    return Card(
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.flash_on, color: Colors.amber, size: 20),
                const SizedBox(width: 8),
                Text(
                  'Realtime Test Controls',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Tap any toggle below to sync states across all connected app instances instantly:',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilterChip(
                  label: Text('Gas Alert: ${sensors.gasAlert ? "ON" : "OFF"}'),
                  selected: sensors.gasAlert,
                  selectedColor: Colors.red.withValues(alpha: 0.3),
                  onSelected: (_) => service.toggleGasAlert(sensors.gasAlert),
                ),
                FilterChip(
                  label: Text('Door: ${sensors.doorOpen ? "OPEN" : "CLOSED"}'),
                  selected: sensors.doorOpen,
                  selectedColor: Colors.amber.withValues(alpha: 0.3),
                  onSelected: (_) => service.toggleDoorState(sensors.doorOpen),
                ),
                FilterChip(
                  label: Text('Motion: ${sensors.motionDetected ? "YES" : "NO"}'),
                  selected: sensors.motionDetected,
                  selectedColor: Colors.orange.withValues(alpha: 0.3),
                  onSelected: (_) => service.toggleMotionState(sensors.motionDetected),
                ),
                FilterChip(
                  label: Text('Occupied: ${sensors.occupied ? "YES" : "NO"}'),
                  selected: sensors.occupied,
                  selectedColor: Colors.purple.withValues(alpha: 0.3),
                  onSelected: (_) => service.toggleOccupied(sensors.occupied),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _confirmMuteBuzzer(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mute Alarm Buzzer?'),
        content: const Text('This will silence the physical active buzzer on the ESP32.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              service.muteBuzzer();
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('Mute Buzzer'),
          ),
        ],
      ),
    );
  }
}
