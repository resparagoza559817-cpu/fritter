import 'package:cloud_firestore/cloud_firestore.dart';

/// One record in the Firestore "expenses" collection.
/// A Firestore document is just a Map of fields, so this class turns itself
/// into a Map (toMap) and builds itself back from a document (fromDoc).
class CloudExpense {
  final String? id; // the document id, made by Firestore (null before saving)
  final String name;
  final String category;
  final String note;
  final int amountCents; // pesos x 100, like the rest of the app
  final DateTime date;

  const CloudExpense({
    this.id,
    required this.name,
    required this.category,
    required this.note,
    required this.amountCents,
    required this.date,
  });

  Map<String, dynamic> toMap() => {
        'name': name,
        'category': category,
        'note': note,
        'amountCents': amountCents,
        'date': Timestamp.fromDate(date),
      };

  factory CloudExpense.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final m = doc.data() ?? {};
    return CloudExpense(
      id: doc.id,
      name: (m['name'] ?? '') as String,
      category: (m['category'] ?? 'General') as String,
      note: (m['note'] ?? '') as String,
      amountCents: (m['amountCents'] ?? 0) as int,
      date: ((m['date'] as Timestamp?) ?? Timestamp.now()).toDate(),
    );
  }
}
