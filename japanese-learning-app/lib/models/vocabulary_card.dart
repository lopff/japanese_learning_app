class VocabularyCard {
  final int? id;
  final String word;
  final String? reading;
  final String? meaning;
  final String? exampleSentence;
  final String? sourceInfo;
  final DateTime createdAt;

  VocabularyCard({
    this.id,
    required this.word,
    this.reading,
    this.meaning,
    this.exampleSentence,
    this.sourceInfo,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'word': word,
      'reading': reading,
      'meaning': meaning,
      'exampleSentence': exampleSentence,
      'sourceInfo': sourceInfo,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory VocabularyCard.fromMap(Map<String, dynamic> map) {
    return VocabularyCard(
      id: map['id'],
      word: map['word'],
      reading: map['reading'],
      meaning: map['meaning'],
      exampleSentence: map['exampleSentence'],
      sourceInfo: map['sourceInfo'],
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}