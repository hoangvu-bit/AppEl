/// Model Bài báo (Phiên bản tiếng Anh chuẩn duy nhất + bản gốc tiếng Việt đối chiếu)
class Article {
  final String id;
  final String titleEn;
  final String titleVi;
  final String category;
  final String imageUrl;
  final String sourceUrl;
  final String sourceName;
  final String contentEn;
  final String contentVi;
  final List<String> highlightWords;
  final String createdAt;
  final String publishedAt;
  final bool isNew;
  final bool isBookmarked;
  final DateTime? lastOpenedAt;
  final DateTime? unbookmarkedAt;
  final int hotScore;

  const Article({
    required this.id,
    required this.titleEn,
    this.titleVi = '',
    required this.category,
    required this.imageUrl,
    this.sourceUrl = '',
    this.sourceName = '',
    required this.contentEn,
    this.contentVi = '',
    this.highlightWords = const [],
    required this.createdAt,
    this.publishedAt = '',
    this.isNew = false,
    this.isBookmarked = false,
    this.lastOpenedAt,
    this.unbookmarkedAt,
    this.hotScore = 0,
  });

  Article copyWith({
    String? id,
    String? titleEn,
    String? titleVi,
    String? category,
    String? imageUrl,
    String? sourceUrl,
    String? sourceName,
    String? contentEn,
    String? contentVi,
    List<String>? highlightWords,
    String? createdAt,
    String? publishedAt,
    bool? isNew,
    bool? isBookmarked,
    DateTime? lastOpenedAt,
    DateTime? unbookmarkedAt,
    bool clearUnbookmarkedAt = false,
    int? hotScore,
  }) {
    return Article(
      id: id ?? this.id,
      titleEn: titleEn ?? this.titleEn,
      titleVi: titleVi ?? this.titleVi,
      category: category ?? this.category,
      imageUrl: imageUrl ?? this.imageUrl,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceName: sourceName ?? this.sourceName,
      contentEn: contentEn ?? this.contentEn,
      contentVi: contentVi ?? this.contentVi,
      highlightWords: highlightWords ?? this.highlightWords,
      createdAt: createdAt ?? this.createdAt,
      publishedAt: publishedAt ?? this.publishedAt,
      isNew: isNew ?? this.isNew,
      isBookmarked: isBookmarked ?? this.isBookmarked,
      lastOpenedAt: lastOpenedAt ?? this.lastOpenedAt,
      unbookmarkedAt: clearUnbookmarkedAt ? null : (unbookmarkedAt ?? this.unbookmarkedAt),
      hotScore: hotScore ?? this.hotScore,
    );
  }

  /// Getters tương thích song ngữ và viết tắt
  String get title => titleEn;
  String get titleVn => titleVi;
  String get content => contentEn;
  String get contentVn => contentVi;

  /// Tên nguồn báo được trích xuất (Ví dụ: "BBC News", "The Guardian", "VnExpress", "TechCrunch")
  String get displaySourceName {
    if (sourceName.isNotEmpty &&
        sourceName.toLowerCase() != 'news' &&
        sourceName.toLowerCase() != 'general') {
      return sourceName;
    }
    final url = sourceUrl.toLowerCase();
    if (url.contains('bbc.com') || url.contains('bbci.co.uk')) return 'BBC News';
    if (url.contains('theguardian.com')) return 'The Guardian';
    if (url.contains('techcrunch.com')) return 'TechCrunch';
    if (url.contains('wired.com')) return 'Wired';
    if (url.contains('sciencedaily.com')) return 'ScienceDaily';
    if (url.contains('aljazeera.com')) return 'Al Jazeera';
    if (url.contains('npr.org')) return 'NPR News';
    if (url.contains('vnexpress.net')) return 'VnExpress';
    if (url.contains('vietnamnews.vn')) return 'Vietnam News';
    if (url.contains('vietnamplus.vn')) return 'VietnamPlus';
    if (url.contains('cnn.com')) return 'CNN';
    if (url.contains('reuters.com')) return 'Reuters';
    if (url.contains('nytimes.com')) return 'New York Times';
    if (url.contains('bloomberg.com')) return 'Bloomberg';
    if (url.contains('dantri.com.vn')) return 'Dân Trí';
    if (url.contains('tuoitre.vn')) return 'Tuổi Trẻ';
    if (url.contains('thanhnien.vn')) return 'Thanh Niên';
    if (url.contains('vietnamnet.vn')) return 'VietnamNet';
    if (sourceUrl.isNotEmpty) {
      try {
        final uri = Uri.tryParse(sourceUrl);
        if (uri != null && uri.host.isNotEmpty) {
          final host = uri.host.replaceFirst('www.', '').replaceFirst('e.', '');
          return host;
        }
      } catch (_) {}
    }
    return 'Báo Quốc tế';
  }

  /// Parse chuỗi thời gian xuất bản linh hoạt (ISO-8601, SQL datetime, hoặc RFC 822 RSS)
  static DateTime? parseDateTimeFlexible(String rawValue) {
    final raw = rawValue.trim();
    if (raw.isEmpty) return null;

    // 1. Parse chuẩn ISO hoặc SQL (ví dụ: "2026-11-12 03:52:44" hoặc "2026-11-12T03:52:44.000Z")
    DateTime? d = DateTime.tryParse(raw);
    if (d != null) return d;

    // 2. Thử thay thế dấu / thành -
    d = DateTime.tryParse(raw.replaceAll('/', '-'));
    if (d != null) return d;

    // 3. Parse định dạng RFC 822 / 2822 RSS (ví dụ: "Thu, 12 Nov 2026 03:52:44 GMT" hoặc "12 Nov 2026")
    try {
      const months = {
        'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'may': 5, 'jun': 6,
        'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12
      };
      final match = RegExp(
        r'(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})(?:\s+(\d{1,2}):(\d{1,2})(?::(\d{1,2}))?)?',
      ).firstMatch(raw);
      if (match != null) {
        final day = int.parse(match.group(1)!);
        final monthStr = match.group(2)!.toLowerCase();
        final month = months[monthStr] ?? 1;
        final year = int.parse(match.group(3)!);
        final hour = match.group(4) != null ? int.parse(match.group(4)!) : 0;
        final minute = match.group(5) != null ? int.parse(match.group(5)!) : 0;
        final second = match.group(6) != null ? int.parse(match.group(6)!) : 0;
        return DateTime(year, month, day, hour, minute, second);
      }
    } catch (_) {}

    return null;
  }

  /// Trích xuất và parse chính xác thời điểm xuất bản thực tế của bài báo
  DateTime? get publicationDateTime {
    final raw = publishedAt.isNotEmpty ? publishedAt : createdAt;
    return parseDateTimeFlexible(raw);
  }

  /// Huy hiệu ngày hiển thị ở góc trên bên phải ảnh bài báo:
  /// - Xuất bản hôm nay: "HÔM NAY"
  /// - Xuất bản hôm qua: "HÔM QUA"
  /// - Xa hơn (từ 2 ngày trước trở về trước): null (tự động biến mất hoàn toàn)
  String? get dateBadgeText {
    final parsed = publicationDateTime;
    if (parsed == null) {
      return isNew ? 'HÔM NAY' : null;
    }

    final local = parsed.toLocal();
    final now = DateTime.now();

    if (local.year == now.year && local.month == now.month && local.day == now.day) {
      return 'HÔM NAY';
    }

    final yesterday = now.subtract(const Duration(days: 1));
    if (local.year == yesterday.year && local.month == yesterday.month && local.day == yesterday.day) {
      return 'HÔM QUA';
    }

    // Xa hơn hôm qua -> tự động biến mất hoàn toàn
    return null;
  }

  /// Định dạng ngày xuất bản thực tế: "Hôm nay", "Hôm qua", hoặc "dd/MM/yyyy"
  String get formattedDate {
    final parsed = publicationDateTime;
    if (parsed == null) {
      return publishedAt.isNotEmpty ? publishedAt : 'Hôm nay';
    }

    final local = parsed.toLocal();
    final now = DateTime.now();

    if (local.year == now.year && local.month == now.month && local.day == now.day) {
      return 'Hôm nay';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (local.year == yesterday.year && local.month == yesterday.month && local.day == yesterday.day) {
      return 'Hôm qua';
    }

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final year = local.year;
    return '$day/$month/$year';
  }

  /// Kiểm tra xem bài báo có thực sự xuất bản trong ngày hôm nay hay không
  bool get isToday {
    final parsed = publicationDateTime;
    if (parsed != null) {
      final local = parsed.toLocal();
      final now = DateTime.now();
      return local.year == now.year && local.month == now.month && local.day == now.day;
    }
    return isNew;
  }

  /// Thời điểm dùng để sắp xếp danh sách bài báo giảm dần theo ngày xuất bản (mới nhất lên top)
  DateTime get sortDateTime {
    final parsed = publicationDateTime;
    if (parsed != null) return parsed;
    if (isNew) return DateTime.now();
    final created = DateTime.tryParse(createdAt);
    if (created != null) return created;
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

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

    final createdAt = json['created_at']?.toString() ??
        json['createdAt']?.toString() ??
        DateTime.now().toIso8601String();

    final publishedAt = json['published_at']?.toString() ??
        json['publishedAt']?.toString() ??
        createdAt;

    final isNew = json['is_new'] == true || json['isNew'] == true;
    final isBookmarked = json['is_bookmarked'] == true || json['isBookmarked'] == true;

    DateTime? lastOpenedAt;
    final lastOpenedVal = json['last_opened_at'] ?? json['lastOpenedAt'];
    if (lastOpenedVal != null) {
      lastOpenedAt = DateTime.tryParse(lastOpenedVal.toString());
    }

    DateTime? unbookmarkedAt;
    final unbookmarkedVal = json['unbookmarked_at'] ?? json['unbookmarkedAt'];
    if (unbookmarkedVal != null) {
      unbookmarkedAt = DateTime.tryParse(unbookmarkedVal.toString());
    }

    final titleEnVal = json['title_en'] as String? ??
        json['titleEn'] as String? ??
        json['title'] as String? ??
        'English Article';

    final titleViVal = json['title_vi'] as String? ??
        json['titleVi'] as String? ??
        json['title_vn'] as String? ??
        json['titleVn'] as String? ??
        '';

    final contentEnVal = json['content_en'] as String? ??
        json['contentEn'] as String? ??
        json['content'] as String? ??
        '';

    final contentViVal = json['content_vi'] as String? ??
        json['contentVi'] as String? ??
        json['content_vn'] as String? ??
        json['contentVn'] as String? ??
        '';

    return Article(
      id: json['id']?.toString() ?? 'art_${DateTime.now().millisecondsSinceEpoch}',
      titleEn: titleEnVal,
      titleVi: titleViVal,
      category: json['category'] as String? ?? 'General',
      imageUrl: json['image_url'] as String? ??
          json['imageUrl'] as String? ??
          'https://images.unsplash.com/photo-1585829365295-ab7cd400c167?w=1000&q=80',
      sourceUrl: json['source_url'] as String? ?? json['sourceUrl'] as String? ?? '',
      sourceName: json['source_name'] as String? ?? json['sourceName'] as String? ?? '',
      contentEn: contentEnVal,
      contentVi: contentViVal,
      highlightWords: highlights,
      createdAt: createdAt,
      publishedAt: publishedAt,
      isNew: isNew,
      isBookmarked: isBookmarked,
      lastOpenedAt: lastOpenedAt,
      unbookmarkedAt: unbookmarkedAt,
      hotScore: (json['hot_score'] as num?)?.toInt() ??
          (json['hotScore'] as num?)?.toInt() ??
          0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': titleEn,
      'title_en': titleEn,
      'title_vn': titleVi,
      'title_vi': titleVi,
      'category': category,
      'image_url': imageUrl,
      'source_url': sourceUrl,
      'source_name': sourceName.isNotEmpty ? sourceName : displaySourceName,
      'content': contentEn,
      'content_en': contentEn,
      'content_vn': contentVi,
      'content_vi': contentVi,
      'highlight_words': highlightWords,
      'created_at': createdAt,
      'published_at': publishedAt,
      'is_new': isNew,
      'is_bookmarked': isBookmarked,
      'last_opened_at': lastOpenedAt?.toIso8601String(),
      'unbookmarked_at': unbookmarkedAt?.toIso8601String(),
      'hot_score': hotScore,
    };
  }
}

/// Model Định nghĩa Từ vựng (Dùng cho tra từ, Sổ tay từ vựng & Đọc báo theo chủ đề)
class WordDefinition {
  final String word;
  final String lemma;
  final String phonetic;
  final String partOfSpeech;
  final String meaningVi;
  final String exampleEn;
  final String exampleVi;
  final String contextSentence;
  final String? sourceArticleTitle;
  final String? sourceArticleId;
  final bool isMastered;
  final bool isSaved;
  final String? articleId;
  final DateTime? savedAt;
  final String? deckId;
  final String? level;

  const WordDefinition({
    required this.word,
    required this.lemma,
    required this.phonetic,
    required this.partOfSpeech,
    required this.meaningVi,
    required this.exampleEn,
    required this.exampleVi,
    this.contextSentence = '',
    this.sourceArticleTitle,
    String? sourceArticleId,
    this.isMastered = false,
    this.isSaved = false,
    String? articleId,
    this.savedAt,
    this.deckId,
    this.level,
  })  : sourceArticleId = sourceArticleId ?? articleId,
        articleId = articleId ?? sourceArticleId;

  WordDefinition copyWith({
    String? word,
    String? lemma,
    String? phonetic,
    String? partOfSpeech,
    String? meaningVi,
    String? exampleEn,
    String? exampleVi,
    String? contextSentence,
    String? sourceArticleTitle,
    String? sourceArticleId,
    bool? isMastered,
    bool? isSaved,
    String? articleId,
    DateTime? savedAt,
    String? deckId,
    String? level,
  }) {
    final nextArticleId = sourceArticleId ?? articleId ?? this.sourceArticleId ?? this.articleId;
    return WordDefinition(
      word: word ?? this.word,
      lemma: lemma ?? this.lemma,
      phonetic: phonetic ?? this.phonetic,
      partOfSpeech: partOfSpeech ?? this.partOfSpeech,
      meaningVi: meaningVi ?? this.meaningVi,
      exampleEn: exampleEn ?? this.exampleEn,
      exampleVi: exampleVi ?? this.exampleVi,
      contextSentence: contextSentence ?? this.contextSentence,
      sourceArticleTitle: sourceArticleTitle ?? this.sourceArticleTitle,
      sourceArticleId: nextArticleId,
      isMastered: isMastered ?? this.isMastered,
      isSaved: isSaved ?? this.isSaved,
      articleId: nextArticleId,
      savedAt: savedAt ?? this.savedAt,
      deckId: deckId ?? this.deckId,
      level: level ?? this.level,
    );
  }

  factory WordDefinition.fromJson(Map<String, dynamic> json) {
    final resolvedArticleId = json['source_article_id']?.toString() ??
        json['sourceArticleId']?.toString() ??
        json['article_id']?.toString() ??
        json['articleId']?.toString();

    return WordDefinition(
      word: json['word'] as String? ?? '',
      lemma: json['lemma'] as String? ?? json['word'] as String? ?? '',
      phonetic: json['phonetic'] as String? ?? json['ipa'] as String? ?? '',
      partOfSpeech: json['part_of_speech'] as String? ??
          json['partOfSpeech'] as String? ??
          json['pos'] as String? ??
          '',
      meaningVi: json['meaning_vi'] as String? ?? json['meaningVi'] as String? ?? '',
      exampleEn: json['example_en'] as String? ?? json['exampleEn'] as String? ?? '',
      exampleVi: json['example_vi'] as String? ?? json['exampleVi'] as String? ?? '',
      contextSentence:
          json['context_sentence'] as String? ?? json['contextSentence'] as String? ?? '',
      sourceArticleTitle: json['source_article_title'] as String? ??
          json['sourceArticleTitle'] as String?,
      sourceArticleId: resolvedArticleId,
      isMastered: json['is_mastered'] == true || json['isMastered'] == true,
      isSaved: json['is_saved'] as bool? ?? json['isSaved'] as bool? ?? false,
      articleId: resolvedArticleId,
      savedAt: json['saved_at'] != null ? DateTime.tryParse(json['saved_at'].toString()) : null,
      deckId: json['deck_id'] as String? ?? json['deckId'] as String?,
      level: json['level'] as String?,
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
        if (sourceArticleTitle != null) 'source_article_title': sourceArticleTitle,
        if (sourceArticleId != null) 'source_article_id': sourceArticleId,
        'is_mastered': isMastered,
        'is_saved': isSaved,
        'article_id': articleId,
        'saved_at': savedAt?.toIso8601String(),
        if (deckId != null) 'deck_id': deckId,
        if (level != null) 'level': level,
      };
}

/// Nguồn từ vựng cho chế độ Luyện Nối Từ (Word Match)
enum WordMatchSource {
  saved,
  bank,
  combined,
}

extension WordMatchSourceX on WordMatchSource {
  String get labelVi {
    switch (this) {
      case WordMatchSource.saved:
        return 'Từ đã lưu';
      case WordMatchSource.bank:
        return 'Kho từ vựng';
      case WordMatchSource.combined:
        return 'Kết hợp';
    }
  }
}

/// Mức độ giới hạn thời gian cho chế độ Luyện Nối Từ
enum WordMatchDifficulty {
  relaxed,
  standard,
  challenge,
}

extension WordMatchDifficultyX on WordMatchDifficulty {
  String get labelVi {
    switch (this) {
      case WordMatchDifficulty.relaxed:
        return 'Thư giãn';
      case WordMatchDifficulty.standard:
        return 'Tiêu chuẩn';
      case WordMatchDifficulty.challenge:
        return 'Thử thách';
    }
  }

  String get subtitleVi {
    switch (this) {
      case WordMatchDifficulty.relaxed:
        return 'Thoải mái suy nghĩ';
      case WordMatchDifficulty.standard:
        return 'Mặc định cân bằng';
      case WordMatchDifficulty.challenge:
        return 'Phản xạ tốc độ cao';
    }
  }

  int computeTimeLimitSeconds(int pairCount) {
    switch (this) {
      case WordMatchDifficulty.relaxed:
        return 10 + (pairCount * 6);
      case WordMatchDifficulty.standard:
        return 10 + (pairCount * 4);
      case WordMatchDifficulty.challenge:
        return (5 + (pairCount * 2.5)).round();
    }
  }
}

/// Định dạng số giây thành chuỗi mm:ss gọn gàng (ví dụ: 01:10).
String formatWordMatchSeconds(int totalSeconds) {
  final safeSeconds = totalSeconds < 0 ? 0 : totalSeconds;
  final minutes = safeSeconds ~/ 60;
  final seconds = safeSeconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}

/// Metadata của một bộ từ vựng theo chủ đề đọc báo (đọc từ decks_index.json)
class VocabDeckMeta {
  final String id;
  final String category; // 'news_core' | 'headline_english' | 'technology' | 'business' | 'world' | 'science' | 'lifestyle'
  final String title;
  final String titleEn;
  final String subtitle;
  final String level;
  final String icon;
  final String? imageAsset;
  final String assetPath;
  final int wordCount;

  const VocabDeckMeta({
    required this.id,
    required this.category,
    required this.title,
    this.titleEn = '',
    required this.subtitle,
    required this.level,
    required this.icon,
    this.imageAsset,
    required this.assetPath,
    required this.wordCount,
  });

  static const Set<String> newsBeatCategories = {
    'technology',
    'business',
    'world',
    'science',
    'lifestyle',
  };

  bool get isNewsBeat => newsBeatCategories.contains(category.trim().toLowerCase());

  String get newsBeatLabel {
    switch (category.trim().toLowerCase()) {
      case 'news_core':
        return 'News Core';
      case 'headline_english':
        return 'Headline English';
      case 'technology':
        return 'Technology';
      case 'business':
        return 'Business';
      case 'world':
        return 'World';
      case 'science':
        return 'Science';
      case 'lifestyle':
        return 'Lifestyle';
      default:
        return category;
    }
  }

  static const Map<String, String> _defaultEnglishTitles = {
    'news_core_essentials': 'Reporting Verbs, Transitions & Data Trends',
    'headline_english_essentials': 'Punchy Headline Verbs & Keywords',
    'toeic_contracts': 'Contracts & Commercial Deals',
    'toeic_office_meetings': 'Corporate Governance & Operations',
    'toeic_hr_recruiting': 'Labor Market & Talent',
    'toeic_marketing_sales': 'Marketing, Brands & Revenue',
    'toeic_finance_accounting': 'Finance, Markets & Accounting',
    'toeic_logistics_shipping': 'Global Trade & Supply Chain',
    'toeic_customer_warranty': 'Consumer Market & Policies',
    'toeic_travel_hotels': 'Travel, Aviation & Hospitality',
    'toeic_it_technology': 'Tech, Data & Cybersecurity',
    'toeic_manufacturing_quality': 'Smart Industry & Quality Tech',
    'basic_daily_communication': 'Society & Global Communication',
    'basic_essential_modifiers': 'Everyday Lifestyle Modifiers',
    'basic_advanced_modifiers': 'Analytical & Research Modifiers',
    'career_science_health': 'Science, Medicine & Climate',
    'career_world_society_p1': 'World Affairs & Environment',
    'career_world_society_p2': 'Geopolitics, Law & Media',
    'career_lifestyle_education_p1': 'Lifestyle, Education & Society',
    'career_lifestyle_culture_p2': 'Arts, Culture & Sports',
  };

  /// Tiêu đề tiếng Anh hiển thị nổi bật ở thẻ chủ đề Level 2.
  String get englishTitle {
    if (titleEn.trim().isNotEmpty) return titleEn.trim();
    return _defaultEnglishTitles[id] ?? title;
  }

  /// Tiêu đề tiếng Việt ngắn gọn (lược bỏ tiền tố nhóm nếu có).
  String get vietnameseTitle {
    final idx = title.indexOf(':');
    if (idx != -1 && idx + 1 < title.length) {
      return title.substring(idx + 1).trim();
    }
    return title;
  }

  factory VocabDeckMeta.fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString() ?? '';
    final category = json['category']?.toString() ?? 'news_core';
    final fileName = json['file']?.toString() ?? '';
    final rawAssetPath = json['assetPath']?.toString() ?? json['asset_path']?.toString();
    final resolvedPath = (rawAssetPath != null && rawAssetPath.isNotEmpty)
        ? rawAssetPath
        : 'assets/data/decks/$fileName';

    return VocabDeckMeta(
      id: id,
      category: category,
      title: json['title']?.toString() ?? '',
      titleEn: json['titleEn']?.toString() ??
          json['title_en']?.toString() ??
          (_defaultEnglishTitles[id] ?? ''),
      subtitle: json['subtitle']?.toString() ?? '',
      level: json['level']?.toString() ?? 'B1',
      icon: json['icon']?.toString() ?? 'menu_book',
      imageAsset: json['imageAsset']?.toString() ?? json['image_asset']?.toString(),
      assetPath: resolvedPath,
      wordCount: (json['wordCount'] as num?)?.toInt() ??
          (json['word_count'] as num?)?.toInt() ??
          0,
    );
  }
}

/// Bộ từ vựng tuyển chọn theo chủ đề (tương thích ngược)
class VocabDeck {
  final String id;
  final String title;
  final String subtitle;
  final String category; // 'news_core' | 'headline_english' | news beat category
  final String iconKey;
  final List<WordDefinition> words;

  const VocabDeck({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.iconKey,
    required this.words,
  });

  factory VocabDeck.fromJson(Map<String, dynamic> json) {
    final rawWords = json['words'] as List<dynamic>? ?? [];
    return VocabDeck(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      category: json['category']?.toString() ?? 'career',
      iconKey: json['icon_key']?.toString() ?? json['icon']?.toString() ?? 'book',
      words: rawWords
          .whereType<Map<String, dynamic>>()
          .map(WordDefinition.fromJson)
          .toList(),
    );
  }
}
