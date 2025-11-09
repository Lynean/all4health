import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:all4health/models/calorie_entry.dart';

class CalorieService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _collection = 'calorie_entries';

  Future<void> createEntry(CalorieEntry entry) async {
    try {
      await _firestore.collection(_collection).doc(entry.id).set(entry.toJson());
    } catch (e) {
      throw Exception('Failed to create calorie entry: $e');
    }
  }

  Future<void> updateEntry(CalorieEntry entry) async {
    try {
      final updated = entry.copyWith(updatedAt: DateTime.now());
      await _firestore.collection(_collection).doc(entry.id).update(updated.toJson());
    } catch (e) {
      throw Exception('Failed to update calorie entry: $e');
    }
  }

  Future<void> deleteEntry(String entryId) async {
    try {
      await _firestore.collection(_collection).doc(entryId).delete();
    } catch (e) {
      throw Exception('Failed to delete calorie entry: $e');
    }
  }

  Future<List<CalorieEntry>> getUserEntries(String userId, {int limit = 100}) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('owner_id', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .get();
      return snapshot.docs.map((doc) => CalorieEntry.fromJson(doc.data())).toList();
    } catch (e) {
      throw Exception('Failed to get calorie entries: $e');
    }
  }

  Stream<List<CalorieEntry>> watchUserEntries(String userId, {int limit = 100}) {
    return _firestore
        .collection(_collection)
        .where('owner_id', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => CalorieEntry.fromJson(doc.data())).toList());
  }

  Future<List<CalorieEntry>> getEntriesByDateRange(String userId, DateTime start, DateTime end) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('owner_id', isEqualTo: userId)
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .orderBy('timestamp', descending: true)
          .limit(100)
          .get();
      return snapshot.docs.map((doc) => CalorieEntry.fromJson(doc.data())).toList();
    } catch (e) {
      throw Exception('Failed to get calorie entries by date range: $e');
    }
  }

  Future<double> getTotalCaloriesForDate(String userId, DateTime date) async {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    final entries = await getEntriesByDateRange(userId, start, end);
    double total = 0.0;
    for (final entry in entries) {
      total += entry.calories;
    }
    return total;
  }
}
