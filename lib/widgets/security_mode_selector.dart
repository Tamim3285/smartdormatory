import 'package:material_ui/material_ui.dart';

class SecurityModeSelector extends StatelessWidget {
  final String currentMode;
  final ValueChanged<String> onModeChanged;

  const SecurityModeSelector({
    super.key,
    required this.currentMode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Security Mode',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(
                  value: 'home',
                  label: Text('Home'),
                  icon: Icon(Icons.home),
                ),
                ButtonSegment(
                  value: 'away',
                  label: Text('Away'),
                  icon: Icon(Icons.directions_run),
                ),
                ButtonSegment(
                  value: 'sleep',
                  label: Text('Sleep'),
                  icon: Icon(Icons.nights_stay),
                ),
              ],
              selected: {currentMode},
              onSelectionChanged: (Set<String> newSelection) {
                onModeChanged(newSelection.first);
              },
            ),
            const SizedBox(height: 16),
            Text(
              _getModeDescription(currentMode),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }

  String _getModeDescription(String mode) {
    switch (mode) {
      case 'home':
        return 'Disarmed. Only Gas and Smoke sensors are active.';
      case 'away':
        return 'Armed. Motion, Door, Gas, and Smoke sensors are active.';
      case 'sleep':
        return 'Armed (Night). Door, Gas, and Smoke sensors are active. Motion ignored.';
      default:
        return '';
    }
  }
}
