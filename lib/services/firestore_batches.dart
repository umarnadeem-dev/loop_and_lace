import 'package:cloud_firestore/cloud_firestore.dart';

/// Applies [data] to every product where [field] equals [value], split into
/// batches because Firestore accepts at most 500 writes per commit.
Future<void> updateProductsWhereEqual(
  FirebaseFirestore db, {
  required String field,
  required String value,
  required Map<String, dynamic> data,
}) async {
  const chunkSize = 400;
  final snap =
      await db.collection('products').where(field, isEqualTo: value).get();
  for (var start = 0; start < snap.docs.length; start += chunkSize) {
    final batch = db.batch();
    for (final doc in snap.docs.skip(start).take(chunkSize)) {
      batch.update(doc.reference, data);
    }
    await batch.commit();
  }
}
