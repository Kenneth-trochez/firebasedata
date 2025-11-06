import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoneService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Crear nota con categoría
  Future<void> addNote(String text, String category) async {
    await _db.collection('notes').add({
      'text': text,
      'category': category,
      'createAt': DateTime.now(),
    });
  }

  // Leer notas
  Stream<QuerySnapshot> getNotesStream() {
    return _db
        .collection('notes')
        .orderBy('createAt', descending: true)
        .snapshots();
  }

  // Obtener categorías únicas
  Future<List<String>> getCategories() async {
    final snapshot = await _db.collection('notes').get();
    final categories = snapshot.docs
        .map((doc) => doc['category']?.toString() ?? '')
        .where((c) => c.isNotEmpty)
        .toSet()
        .toList();
    return categories;
  }

  // Actualizar nota con categoría
  Future<void> updateNote(String id, String text, String category) async {
    await _db.collection('notes').doc(id).update({
      'text': text,
      'category': category,
    });
  }

  // Eliminar nota
  Future<void> deleteNote(String id) async {
    await _db.collection('notes').doc(id).delete();
  }
}