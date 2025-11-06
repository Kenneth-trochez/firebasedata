import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_config.dart';
import 'firestone_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: firebaseConfig);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Notas con Firebase',
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.deepPurple),
      home: const NotesPage(),
    );
  }
}

class NotesPage extends StatefulWidget {
  const NotesPage({super.key});
  @override
  State<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<NotesPage> {
  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _categoryController = TextEditingController();
  final FirestoneService _service = FirestoneService();

  String? _selectedCategory;
  List<String> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final cats = await _service.getCategories();
    setState(() {
      _categories = cats;
      _selectedCategory ??= 'Todas'; // Siempre tener "Todas" seleccionada al inicio
    });
  }

  Future<void> _addNote() async {
    final text = _noteController.text.trim();
    final category = _categoryController.text.trim().isEmpty
        ? 'General'
        : _categoryController.text.trim();
    if (text.isEmpty) return;

    await _service.addNote(text, category);
    _noteController.clear();
    _categoryController.clear();
    await _loadCategories(); // recarga categorías
  }

  Future<void> _editNote(String id, String oldText, String oldCategory) async {
    final ctrlText = TextEditingController(text: oldText);
    final ctrlCat = TextEditingController(text: oldCategory);

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Editar nota'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: ctrlText,
              decoration: const InputDecoration(labelText: 'Texto de la nota'),
            ),
            const SizedBox(height: 10),
            Autocomplete<String>(
              initialValue: TextEditingValue(text: oldCategory),
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text.isEmpty) {
                  return _categories;
                }
                return _categories.where((option) => option
                    .toLowerCase()
                    .contains(textEditingValue.text.toLowerCase()));
              },
              onSelected: (value) {
                ctrlCat.text = value;
              },
              fieldViewBuilder:
                  (context, textEditingController, focusNode, _) {
                textEditingController.text = ctrlCat.text;
                return TextField(
                  controller: textEditingController,
                  focusNode: focusNode,
                  decoration:
                  const InputDecoration(labelText: 'Categoría o nueva'),
                  onChanged: (val) => ctrlCat.text = val,
                );
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              final newText = ctrlText.text.trim();
              final newCategory = ctrlCat.text.trim().isEmpty
                  ? 'General'
                  : ctrlCat.text.trim();
              if (newText.isNotEmpty) {
                _service.updateNote(id, newText, newCategory);
                Navigator.pop(context);
                _loadCategories();
              }
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteNote(String id) async {
    await _service.deleteNote(id);
    await _loadCategories(); // recarga categorías
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notas con Firebase')),
      body: Column(
        children: [
          // Campo para nueva nota
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: _noteController,
                  decoration: const InputDecoration(
                    hintText: 'Escribe una nota...',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _addNote(),
                ),
                const SizedBox(height: 8),
                Autocomplete<String>(
                  optionsBuilder: (TextEditingValue textEditingValue) {
                    if (textEditingValue.text.isEmpty) {
                      return _categories;
                    }
                    return _categories.where((option) => option
                        .toLowerCase()
                        .contains(textEditingValue.text.toLowerCase()));
                  },
                  onSelected: (value) {
                    _categoryController.text = value;
                  },
                  fieldViewBuilder:
                      (context, textEditingController, focusNode, _) {
                    textEditingController.text = _categoryController.text;
                    return TextField(
                      controller: textEditingController,
                      focusNode: focusNode,
                      decoration: const InputDecoration(
                        hintText: 'Categoría (nueva o existente)',
                        border: OutlineInputBorder(),
                      ),
                      onChanged: (val) => _categoryController.text = val,
                    );
                  },
                ),
                const SizedBox(height: 8),
                ElevatedButton(onPressed: _addNote, child: const Text('Agregar')),
              ],
            ),
          ),

          // Dropdown de filtrado por categoría
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: DropdownButton<String>(
              value: _selectedCategory ?? 'Todas',
              isExpanded: true,
              items: [
                const DropdownMenuItem(
                    value: 'Todas', child: Text('Todas las categorías')),
                ..._categories
                    .map((c) => DropdownMenuItem(value: c, child: Text(c))),
              ],
              onChanged: (value) {
                setState(() {
                  _selectedCategory = value;
                });
              },
            ),
          ),
          const SizedBox(height: 8),

          // Lista de notas filtrada
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _service.getNotesStream(),
              builder: (context, snapshot) {
                if (!snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());

                final allNotes = snapshot.data!.docs;
                final notes = _selectedCategory == null || _selectedCategory == 'Todas'
                    ? allNotes
                    : allNotes.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final cat = data['category'] ?? '';
                  return cat == _selectedCategory;
                }).toList();

                if (notes.isEmpty)
                  return const Center(child: Text('Sin notas aún'));

                return ListView.builder(
                  itemCount: notes.length,
                  itemBuilder: (context, i) {
                    final doc = notes[i];
                    final data = doc.data() as Map<String, dynamic>;

                    final text = data['text'] ?? '';
                    final category = data.containsKey('category')
                        ? data['category']
                        : 'Sin categoría';
                    final timestamp = data['createAt'] != null
                        ? (data['createAt'] as Timestamp).toDate()
                        : DateTime.now();

                    final formattedDate =
                        '${timestamp.day.toString().padLeft(2, '0')}/${timestamp.month.toString().padLeft(2, '0')}/${timestamp.year} ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';

                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      child: ListTile(
                        title: Text(text),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Categoría: $category'),
                            Text('Creado: $formattedDate'),
                          ],
                        ),
                        onTap: () => _editNote(doc.id, text, category),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete),
                          onPressed: () => _deleteNote(doc.id),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}