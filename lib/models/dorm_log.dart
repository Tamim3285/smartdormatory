class DormLog {
  final String id;
  final String type; // e.g., 'door', 'gas', 'motion'
  final String message;
  final DateTime timestamp;

  DormLog({
    required this.id,
    required this.type,
    required this.message,
    required this.timestamp,
  });
}
