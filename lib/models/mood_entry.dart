import 'package:cloud_firestore/cloud_firestore.dart';

class MoodEntry {
  final String id;
  final String ownerId;
  final String mood;
  final String? notes;
  final List<String> triggers;
  final DateTime timestamp;
  final DateTime createdAt;
  final DateTime updatedAt;

  MoodEntry({
    required this.id,
    required this.ownerId,
    required this.mood,
    this.notes,
    this.triggers = const [],
    required this.timestamp,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'owner_id': ownerId,
    'mood': mood,
    'notes': notes,
    'triggers': triggers,
    'timestamp': Timestamp.fromDate(timestamp),
    'created_at': Timestamp.fromDate(createdAt),
    'updated_at': Timestamp.fromDate(updatedAt),
  };

  factory MoodEntry.fromJson(Map<String, dynamic> json) => MoodEntry(
    id: json['id'] as String,
    ownerId: json['owner_id'] as String,
    mood: json['mood'] as String,
    notes: json['notes'] as String?,
    triggers: (json['triggers'] as List<dynamic>?)?.cast<String>() ?? [],
    timestamp: (json['timestamp'] as Timestamp).toDate(),
    createdAt: (json['created_at'] as Timestamp).toDate(),
    updatedAt: (json['updated_at'] as Timestamp).toDate(),
  );

  MoodEntry copyWith({
    String? id,
    String? ownerId,
    String? mood,
    String? notes,
    List<String>? triggers,
    DateTime? timestamp,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => MoodEntry(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    mood: mood ?? this.mood,
    notes: notes ?? this.notes,
    triggers: triggers ?? this.triggers,
    timestamp: timestamp ?? this.timestamp,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
