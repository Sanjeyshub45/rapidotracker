import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String get _uid => _auth.currentUser?.uid ?? '';
  
  String get _todayDateStr => DateFormat('yyyy-MM-dd').format(DateTime.now());

  // Reference to user's daily records collection
  CollectionReference<Map<String, dynamic>> get _dailyRecordsRef {
    if (_uid.isEmpty) throw Exception("User not authenticated");
    return _db.collection('users').doc(_uid).collection('daily_records');
  }

  // Stream today's record
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamTodayRecord() {
    return _dailyRecordsRef.doc(_todayDateStr).snapshots();
  }

  // Save or update a record for a specific date
  Future<void> saveDailyRecord(double fuel, double returns, double hoursDriven, {String? dateStr, String? timing}) async {
    final targetDate = dateStr ?? _todayDateStr;
    final double profit = returns - fuel;

    await _dailyRecordsRef.doc(targetDate).set({
      'date': targetDate,
      'fuelExpense': fuel,
      'totalEarnings': returns,
      'hoursDriven': hoursDriven,
      if (timing != null) 'timing': timing,
      'profit': profit,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // Stream all records ordered by date descending
  Stream<QuerySnapshot<Map<String, dynamic>>> streamAllRecords() {
    return _dailyRecordsRef.orderBy('date', descending: true).snapshots();
  }

  // Delete a specific record
  Future<void> deleteRecord(String dateStr) async {
    await _dailyRecordsRef.doc(dateStr).delete();
  }
}
