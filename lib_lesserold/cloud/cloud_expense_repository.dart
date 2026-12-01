import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'cloud_expense.dart';

/// A readable error message the screens can show as-is.
class CloudException implements Exception {
  final String message;
  const CloudException(this.message);
  @override
  String toString() => message;
}

/// All the Firestore code lives here: Create, Read, Update, Delete.
class CloudExpenseRepository {
  final CollectionReference<Map<String, dynamic>> _col =
      FirebaseFirestore.instance.collection('expenses');

  /// READ: a live list. Every time the data changes, a new list arrives.
  Stream<List<CloudExpense>> watchAll() => _col
      .orderBy('date', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map(CloudExpense.fromDoc).toList());

  /// CREATE: adds a new document. Firestore makes the id.
  Future<void> create(CloudExpense e) => _run(() => _col.add(e.toMap()));

  /// UPDATE: changes the fields of an existing document.
  Future<void> update(CloudExpense e) =>
      _run(() => _col.doc(e.id).update(e.toMap()));

  /// DELETE: removes the document.
  Future<void> delete(String id) => _run(() => _col.doc(id).delete());

  /// Runs a Firestore call and turns the usual failures into plain messages.
  /// Offline, Firestore keeps the write and finishes it later, so the call
  /// never completes; the timeout lets us tell the user instead of freezing.
  Future<void> _run(Future<void> Function() action) async {
    try {
      await action().timeout(const Duration(seconds: 8));
    } on TimeoutException {
      throw const CloudException(
          'No connection. The change is kept and will upload when you are back online.');
    } on FirebaseException catch (e) {
      switch (e.code) {
        case 'permission-denied':
          throw const CloudException(
              'Firestore refused this. Check that your Firestore rules are in test mode.');
        case 'unavailable':
          throw const CloudException('No internet connection.');
        case 'not-found':
          throw const CloudException('That record no longer exists.');
        default:
          throw CloudException('Something went wrong (${e.code}).');
      }
    }
  }
}
