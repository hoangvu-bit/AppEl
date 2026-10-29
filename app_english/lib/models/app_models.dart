/// Model Bài báo (Phiên bản tiếng Anh chuẩn duy nhất + bản gốc tiếng Việt đối chiếu)
class Article {
  final String id;
  final String titleEn;
  final String titleVi;
  final String category;
  final String imageUrl;
  final String sourceUrl;
  final String contentEn;
  final String contentVi;
  final List<String> highlightWords;
  final String createdAt;

  const Article({
    required this.id,
    required this.titleEn,
    this.titleVi = '',
    required this.category,
    required this.imageUrl,
    this.sourceUrl = '',
    required this.contentEn,
    this.contentVi = '',
    this.highlightWords = const [],
    required this.createdAt,
  });

  /// Ước tính thời gian đọc bài báo (phút) dựa trên số lượng từ tiếng Anh
  int get estimatedReadingTime {
    final words = contentEn.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final minutes = (words / 130).ceil();
    return minutes < 1 ? 1 : minutes;
  }

  factory Article.fromJson(Map<String, dynamic> json) {
    List<String> highlights = [];
    if (json['highlight_words'] != null && json['highlight_words'] is List) {
      highlights = (json['highlight_words'] as List).map((e) => e.toString()).toList();
    } else if (json['highlightWords'] != null && json['highlightWords'] is List) {
      highlights = (json['highlightWords'] as List).map((e) => e.toString()).toList();
    }

    return Article(
      id: json['id']?.toString() ?? 'art_${DateTime.now().millisecondsSinceEpoch}',
      titleEn: json['title_en'] as String? ?? json['titleEn'] as String? ?? 'English Article',
      titleVi: json['title_vi'] as String? ?? json['titleVi'] as String? ?? '',
      category: json['category'] as String? ?? 'General',
      imageUrl: json['image_url'] as String? ??
          json['imageUrl'] as String? ??
          'https://images.unsplash.com/photo-1585829365295-ab7cd400c167?w=1000&q=80',
      sourceUrl: json['source_url'] as String? ?? json['sourceUrl'] as String? ?? '',
      contentEn: json['content_en'] as String? ?? json['contentEn'] as String? ?? '',
      contentVi: json['content_vi'] as String? ?? json['contentVi'] as String? ?? '',
      highlightWords: highlights,
      createdAt: json['created_at']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title_en': titleEn,
      'title_vi': titleVi,
      'category': category,
      'image_url': imageUrl,
      'source_url': sourceUrl,
      'content_en': contentEn,
      'content_vi': contentVi,
      'highlight_words': highlightWords,
      'created_at': createdAt,
    };
  }
}

/// Model Định nghĩa Từ vựng (Dùng cho tra từ & Sổ tay từ vựng)
class WordDefinition {
  final String word;
  final String lemma;
  final String phonetic;
  final String partOfSpeech;
  final String meaningVi;
  final String exampleEn;
  final String exampleVi;
  final String contextSentence;
  final bool isSaved;
  final String? articleId;
  final DateTime? savedAt;

  const WordDefinition({
    required this.word,
    required this.lemma,
    required this.phonetic,
    required this.partOfSpeech,
    required this.meaningVi,
    required this.exampleEn,
    required this.exampleVi,
    this.contextSentence = '',
    this.isSaved = false,
    this.articleId,
    this.savedAt,
  });

  WordDefinition copyWith({
    String? word,
    String? lemma,
    String? phonetic,
    String? partOfSpeech,
    String? meaningVi,
    String? exampleEn,
    String? exampleVi,
    String? contextSentence,
    bool? isSaved,
    String? articleId,
    DateTime? savedAt,
  }) {
    return WordDefinition(
      word: word ?? this.word,
      lemma: lemma ?? this.lemma,
      phonetic: phonetic ?? this.phonetic,
      partOfSpeech: partOfSpeech ?? this.partOfSpeech,
      meaningVi: meaningVi ?? this.meaningVi,
      exampleEn: exampleEn ?? this.exampleEn,
      exampleVi: exampleVi ?? this.exampleVi,
      contextSentence: contextSentence ?? this.contextSentence,
      isSaved: isSaved ?? this.isSaved,
      articleId: articleId ?? this.articleId,
      savedAt: savedAt ?? this.savedAt,
    );
  }

  factory WordDefinition.fromJson(Map<String, dynamic> json) {
    return WordDefinition(
      word: json['word'] as String? ?? '',
      lemma: json['lemma'] as String? ?? json['word'] as String? ?? '',
      phonetic: json['phonetic'] as String? ?? '',
      partOfSpeech: json['part_of_speech'] as String? ?? json['partOfSpeech'] as String? ?? '',
      meaningVi: json['meaning_vi'] as String? ?? json['meaningVi'] as String? ?? '',
      exampleEn: json['example_en'] as String? ?? json['exampleEn'] as String? ?? '',
      exampleVi: json['example_vi'] as String? ?? json['exampleVi'] as String? ?? '',
      contextSentence: json['context_sentence'] as String? ?? json['contextSentence'] as String? ?? '',
      isSaved: json['is_saved'] as bool? ?? json['isSaved'] as bool? ?? false,
      articleId: json['article_id'] as String? ?? json['articleId'] as String?,
      savedAt: json['saved_at'] != null ? DateTime.tryParse(json['saved_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'word': word,
        'lemma': lemma,
        'phonetic': phonetic,
        'part_of_speech': partOfSpeech,
        'meaning_vi': meaningVi,
        'example_en': exampleEn,
        'example_vi': exampleVi,
        'context_sentence': contextSentence,
        'is_saved': isSaved,
        'article_id': articleId,
        'saved_at': savedAt?.toIso8601String(),
      };
}
