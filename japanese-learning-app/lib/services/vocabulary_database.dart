import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/vocabulary_card.dart';

class VocabularyDatabase {
  static final VocabularyDatabase instance = VocabularyDatabase._init();
  static Database? _database;

  VocabularyDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('vocabulary.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE vocabulary (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        word TEXT NOT NULL,
        reading TEXT,
        meaning TEXT,
        exampleSentence TEXT,
        sourceInfo TEXT,
        createdAt TEXT NOT NULL
      )
    ''');
  }

  Future<VocabularyCard> saveWord(VocabularyCard card) async {
    try {
      final db = await database;
      final id = await db.insert('vocabulary', card.toMap());
      return card.copyWith(id: id);
    } catch (e) {
      print('saveWord failed (no DB): $e');
      return card;
    }
  }

  Future<List<VocabularyCard>> getAllWords() async {
    try {
      final db = await database;
      final maps = await db.query('vocabulary', orderBy: 'createdAt DESC');
      return maps.map((m) => VocabularyCard.fromMap(m)).toList();
    } catch (e) {
      print('getAllWords failed (no DB): $e');
      return <VocabularyCard>[];
    }
  }

  Future<int> deleteWord(int id) async {
    try {
      final db = await database;
      return await db.delete('vocabulary', where: 'id = ?', whereArgs: [id]);
    } catch (e) {
      print('deleteWord failed (no DB): $e');
      return 0;
    }
  }

  Future<void> close() async {
    final db = await database;
    await db.close();
  }
}

extension VocabularyCardExtension on VocabularyCard {
  VocabularyCard copyWith({
    int? id,
    String? word,
    String? reading,
    String? meaning,
    String? exampleSentence,
    String? sourceInfo,
    DateTime? createdAt,
  }) {
    return VocabularyCard(
      id: id ?? this.id,
      word: word ?? this.word,
      reading: reading ?? this.reading,
      meaning: meaning ?? this.meaning,
      exampleSentence: exampleSentence ?? this.exampleSentence,
      sourceInfo: sourceInfo ?? this.sourceInfo,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}