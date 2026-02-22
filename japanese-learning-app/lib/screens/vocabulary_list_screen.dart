import 'package:flutter/material.dart';
import '../models/vocabulary_card.dart';
import '../services/vocabulary_database.dart';

class VocabularyListScreen extends StatefulWidget {
  const VocabularyListScreen({Key? key}) : super(key: key);

  @override
  State<VocabularyListScreen> createState() => _VocabularyListScreenState();
}

class _VocabularyListScreenState extends State<VocabularyListScreen> {
  List<VocabularyCard> _words = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadVocabulary();
  }

  Future<void> _loadVocabulary() async {
    final words = await VocabularyDatabase.instance.getAllWords();
    setState(() {
      _words = words;
      _isLoading = false;
    });
  }

  Future<void> _deleteWord(int id) async {
    await VocabularyDatabase.instance.deleteWord(id);
    _loadVocabulary();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Vocabulary'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _words.isEmpty
              ? const Center(
                  child: Text(
                    'No vocabulary saved yet.\nWatch videos and tap words to save them!',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                )
              : ListView.builder(
                  itemCount: _words.length,
                  itemBuilder: (context, index) {
                    final card = _words[index];
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: ListTile(
                        title: Text(
                          card.word,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (card.meaning != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  card.meaning!,
                                  style: const TextStyle(fontSize: 16),
                                ),
                              ),
                            if (card.exampleSentence != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  card.exampleSentence!,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Colors.grey[700],
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            if (card.sourceInfo != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  card.sourceInfo!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[500],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteWord(card.id!),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}