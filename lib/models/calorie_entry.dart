import 'package:cloud_firestore/cloud_firestore.dart';

class CalorieEntry {
  final String id;
  final String ownerId;
  final String foodName;
  final double calories;
  final DateTime timestamp;
  final DateTime createdAt;
  final DateTime updatedAt;

  CalorieEntry({
    required this.id,
    required this.ownerId,
    required this.foodName,
    required this.calories,
    required this.timestamp,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'owner_id': ownerId,
    'food_name': foodName,
    'calories': calories,
    'timestamp': Timestamp.fromDate(timestamp),
    'created_at': Timestamp.fromDate(createdAt),
    'updated_at': Timestamp.fromDate(updatedAt),
  };

  factory CalorieEntry.fromJson(Map<String, dynamic> json) => CalorieEntry(
    id: json['id'] as String,
    ownerId: json['owner_id'] as String,
    foodName: json['food_name'] as String,
    calories: (json['calories'] as num).toDouble(),
    timestamp: (json['timestamp'] as Timestamp).toDate(),
    createdAt: (json['created_at'] as Timestamp).toDate(),
    updatedAt: (json['updated_at'] as Timestamp).toDate(),
  );

  CalorieEntry copyWith({
    String? id,
    String? ownerId,
    String? foodName,
    double? calories,
    DateTime? timestamp,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => CalorieEntry(
    id: id ?? this.id,
    ownerId: ownerId ?? this.ownerId,
    foodName: foodName ?? this.foodName,
    calories: calories ?? this.calories,
    timestamp: timestamp ?? this.timestamp,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}
