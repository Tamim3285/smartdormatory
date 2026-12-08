import 'package:material_ui/material_ui.dart';
import '../models/dorm_log.dart';
import '../services/dorm_service_interface.dart';

class LogsScreen extends StatefulWidget {
  final IDormService service;

  const LogsScreen({super.key, required this.service});

  @override
  State<LogsScreen> createState() => _LogsScreenState();
}

class _LogsScreenState extends State<LogsScreen> {
  String _selectedFilter = 'all';

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Filter Chips Bar
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            children: [
              _buildFilterChip('all', 'All Logs', Icons.list),
              const SizedBox(width: 8),
              _buildFilterChip('door', 'Door', Icons.door_front_door),
              const SizedBox(width: 8),
              _buildFilterChip('motion', 'Motion', Icons.directions_run),
              const SizedBox(width: 8),
              _buildFilterChip('gas', 'Gas/Smoke', Icons.air),
              const SizedBox(width: 8),
              _buildFilterChip('system', 'System', Icons.settings),
            ],
          ),
        ),
        const Divider(height: 1),

        // Stream Content
        Expanded(
          child: StreamBuilder<List<DormLog>>(
            stream: widget.service.dormLogsStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return _buildErrorState(context, snapshot.error);
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final allLogs = snapshot.data!;
              final filteredLogs = _selectedFilter == 'all'
                  ? allLogs
                  : allLogs.where((l) => l.type.toLowerCase() == _selectedFilter).toList();

              if (filteredLogs.isEmpty) {
                return _buildEmptyState(context);
              }

              return ListView.separated(
                padding: const EdgeInsets.all(16.0),
                itemCount: filteredLogs.length,
                separatorBuilder: (context, index) => const Divider(height: 1, indent: 64),
                itemBuilder: (context, index) {
                  final log = filteredLogs[index];
                  final color = _getIconColor(log.type);
                  final icon = _getIcon(log.type);

                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: color, size: 24),
                    ),
                    title: Text(
                      log.message,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Text(
                        _formatTimestamp(log.timestamp),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
                      ),
                    ),
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        log.type.toUpperCase(),
                        style: TextStyle(fontSize: 10, color: color, fontWeight: FontWeight.bold),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String filterKey, String label, IconData icon) {
    final isSelected = _selectedFilter == filterKey;
    return FilterChip(
      avatar: Icon(icon, size: 16, color: isSelected ? Colors.white : Colors.grey),
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedFilter = filterKey;
        });
      },
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history_toggle_off, size: 64, color: Colors.grey.withValues(alpha: 0.4)),
          const SizedBox(height: 16),
          Text(
            'No ${_selectedFilter == 'all' ? '' : _selectedFilter} events recorded yet',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Text(
            'Events will automatically log in real-time as sensors trigger.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, dynamic error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.cloud_off, size: 56, color: Colors.orange),
            const SizedBox(height: 16),
            Text(
              'Unable to Sync Logs Stream',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Error: $error\nEnsure Supabase `dorm_logs` table is created.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inSeconds < 60) {
      return 'Just now';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}h ago';
    } else {
      return '${timestamp.day}/${timestamp.month}/${timestamp.year} ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    }
  }

  IconData _getIcon(String type) {
    switch (type.toLowerCase()) {
      case 'door':
        return Icons.door_front_door;
      case 'motion':
        return Icons.directions_run;
      case 'gas':
        return Icons.air;
      case 'system':
        return Icons.settings;
      default:
        return Icons.info_outline;
    }
  }

  Color _getIconColor(String type) {
    switch (type.toLowerCase()) {
      case 'door':
        return Colors.blue;
      case 'motion':
        return Colors.orange;
      case 'gas':
        return Colors.red;
      case 'system':
        return Colors.indigo;
      default:
        return Colors.blueGrey;
    }
  }
}
