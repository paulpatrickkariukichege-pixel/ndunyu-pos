class SyncQueueEntry {
  final int? id; // autoincrement, can be null when inserting
  final String tableName;
  final String operation; // 'INSERT', 'UPDATE', 'DELETE'
  final String recordId;
  final String data; // JSON string
  final int createdAt;
  final int synced; // 0 or 1

  SyncQueueEntry({
    this.id,
    required this.tableName,
    required this.operation,
    required this.recordId,
    required this.data,
    required this.createdAt,
    required this.synced,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'table_name': tableName,
        'operation': operation,
        'record_id': recordId,
        'data': data,
        'created_at': createdAt,
        'synced': synced,
      };

  factory SyncQueueEntry.fromMap(Map<String, dynamic> map) => SyncQueueEntry(
        id: map['id'],
        tableName: map['table_name'],
        operation: map['operation'],
        recordId: map['record_id'],
        data: map['data'],
        createdAt: map['created_at'],
        synced: map['synced'],
      );
}
