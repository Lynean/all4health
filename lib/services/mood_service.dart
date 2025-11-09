import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:all4health/models/mood_entry.dart';

class MoodService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String _collection = 'mood_entries';

  Future<void> createEntry(MoodEntry entry) async {
    try {
      await _firestore.collection(_collection).doc(entry.id).set(entry.toJson());
    } catch (e) {
      throw Exception('Failed to create mood entry: $e');
    }
  }

  Future<void> updateEntry(MoodEntry entry) async {
    try {
      final updated = entry.copyWith(updatedAt: DateTime.now());
      await _firestore.collection(_collection).doc(entry.id).update(updated.toJson());
    } catch (e) {
      throw Exception('Failed to update mood entry: $e');
    }
  }

  Future<void> deleteEntry(String entryId) async {
    try {
      await _firestore.collection(_collection).doc(entryId).delete();
    } catch (e) {
      throw Exception('Failed to delete mood entry: $e');
    }
  }

  Future<List<MoodEntry>> getUserEntries(String userId, {int limit = 100}) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('owner_id', isEqualTo: userId)
          .orderBy('timestamp', descending: true)
          .limit(limit)
          .get();
      return snapshot.docs.map((doc) => MoodEntry.fromJson(doc.data())).toList();
    } catch (e) {
      throw Exception('Failed to get mood entries: $e');
    }
  }

  Stream<List<MoodEntry>> watchUserEntries(String userId, {int limit = 100}) {
    return _firestore
        .collection(_collection)
        .where('owner_id', isEqualTo: userId)
        .orderBy('timestamp', descending: true)
        .limit(limit)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => MoodEntry.fromJson(doc.data())).toList());
  }

  Future<List<MoodEntry>> getEntriesByDateRange(String userId, DateTime start, DateTime end) async {
    try {
      final snapshot = await _firestore
          .collection(_collection)
          .where('owner_id', isEqualTo: userId)
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(start))
          .where('timestamp', isLessThanOrEqualTo: Timestamp.fromDate(end))
          .orderBy('timestamp', descending: true)
          .limit(100)
          .get();
      return snapshot.docs.map((doc) => MoodEntry.fromJson(doc.data())).toList();
    } catch (e) {
      throw Exception('Failed to get mood entries by date range: $e');
    }
  }
}
