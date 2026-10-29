import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../widgets/interactive_article_text.dart';
import '../widgets/word_lookup_bottom_sheet.dart';

class ArticleReaderScreen extends StatefulWidget {
  final Article article;

  const ArticleReaderScreen({
    super.key,
    required this.article,
  });

  @override
  State<ArticleReaderScreen> createState() => _ArticleReaderScreenState();
}

class _ArticleReaderScreenState extends State<ArticleReaderScreen> {
  double _fontSize = 18.0;
  bool _showVietnameseOriginal = false;

  String _findSentenceForWord(String content, String word) {
    if (content.isEmpty) return '';
    final sentences = content.split(RegExp(r'(?<=[.!?])\s+|\n+'));
    final cleanWord = word.toLowerCase().replaceAll(RegExp(r'[^a-zA-Z0-9]'), '');
    for (final s in sentences) {
      final cleanS = s.trim();
      if (cleanS.isEmpty) continue;
      final words = cleanS.toLowerCase().split(RegExp(r'[^a-zA-Z0-9]+'));
      if (words.contains(cleanWord)) {
        return cleanS.length > 220 ? '${cleanS.substring(0, 217)}...' : cleanS;
      }
    }
    return '';
  }

  void _onWordTapped(String word, String sentence) async {
    final def = await DictionaryService.instance.lookupWord(
      word,
      sentence: sentence,
      articleId: widget.article.id,
    );

    if (!mounted) return;
    WordLookupBottomSheet.show(context, def);
  }

  Color _getCategoryColor(String cat) {
    switch (cat.toLowerCase()) {
      case 'technology':
        return const Color(0xFF4F46E5);
      case 'science':
        return const Color(0xFF0284C7);
      case 'world':
        return const Color(0xFF059669);
      case 'business':
        return const Color(0xFFD97706);
      case 'lifestyle':
        return const Color(0xFFE11D48);
      default:
        return const Color(0xFF475569);
    }
  }

  @override
  Widget build(BuildContext context) {
    final article = widget.article;
    final catColor = _getCategoryColor(article.category);
    final hasVietnamese = article.contentVi.isNotEmpty;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Color(0xFF1E293B), size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          article.category.toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: catColor,
            letterSpacing: 0.8,
          ),
        ),
        actions: [
          // Nút bật/tắt đối chiếu tiếng Việt
          if (hasVietnamese)
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _showVietnameseOriginal = !_showVietnameseOriginal;
                });
              },
              icon: Icon(
                _showVietnameseOriginal ? Icons.visibility_off_rounded : Icons.translate_rounded,
                size: 16,
                color: _showVietnameseOriginal ? const Color(0xFF059669) : const Color(0xFF475569),
              ),
              label: Text(
                _showVietnameseOriginal ? 'Ẩn tiếng Việt' : 'Bản tiếng Việt',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _showVietnameseOriginal ? const Color(0xFF059669) : const Color(0xFF475569),
                ),
              ),
            ),
          // Giảm cỡ chữ
          IconButton(
            tooltip: 'Giảm cỡ chữ',
            icon: const Icon(Icons.text_decrease_rounded, color: Color(0xFF475569), size: 20),
            onPressed: () {
              if (_fontSize > 14.0) {
                setState(() => _fontSize -= 1.5);
              }
            },
          ),
          // Tăng cỡ chữ
          IconButton(
            tooltip: 'Tăng cỡ chữ',
            icon: const Icon(Icons.text_increase_rounded, color: Color(0xFF475569), size: 20),
            onPressed: () {
              if (_fontSize < 28.0) {
                setState(() => _fontSize += 1.5);
              }
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Banner nhắc nhở Chạm tra từ
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF2FF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFC7D2FE)),
              ),
              child: Row(
                children: const [
                  Icon(Icons.touch_app_rounded, size: 18, color: Color(0xFF4F46E5)),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chạm vào bất kỳ từ nào để tra nghĩa & lưu từ vào sổ tay.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF3730A3),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Tiêu đề Tiếng Anh
            Text(
              article.titleEn,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                height: 1.3,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 8),

            // Tiêu đề Tiếng Việt gốc (nếu có)
            if (article.titleVi.isNotEmpty) ...[
              Text(
                article.titleVi,
                style: TextStyle(
                  fontSize: 14.5,
                  color: Colors.grey.shade700,
                  fontStyle: FontStyle.italic,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 10),
            ],

            // Thông tin thời gian đọc
            Row(
              children: [
                Icon(Icons.schedule_rounded, size: 15, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  '${article.estimatedReadingTime} phút đọc',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                if (article.sourceUrl.isNotEmpty) ...[
                  const SizedBox(width: 14),
                  const Icon(Icons.link_rounded, size: 15, color: Color(0xFF0284C7)),
                  const SizedBox(width: 4),
                  const Text(
                    'Dịch từ URL',
                    style: TextStyle(fontSize: 12, color: Color(0xFF0284C7), fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),

            // Ảnh bài viết
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.network(
                article.imageUrl,
                width: double.infinity,
                height: 200,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 20),

            // BẢN DỊCH TIẾNG VIỆT ĐỐI CHIẾU (NẾU ĐƯỢC BẬT)
            if (_showVietnameseOriginal && hasVietnamese) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 24),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: const [
                        Icon(Icons.translate_rounded, size: 18, color: Color(0xFF16A34A)),
                        SizedBox(width: 8),
                        Text(
                          'BẢN GỐC TIẾNG VIỆT (ĐỐI CHIẾU)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF16A34A),
                            letterSpacing: 0.8,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      article.contentVi,
                      style: TextStyle(
                        fontSize: _fontSize - 2,
                        color: const Color(0xFF166534),
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // NỘI DUNG VĂN BẢN TIẾNG ANH (CHẠM ĐỂ TRA TỪ)
            InteractiveArticleText(
              content: article.contentEn,
              highlightWords: article.highlightWords,
              fontSize: _fontSize,
              onWordTap: _onWordTapped,
            ),

            const SizedBox(height: 30),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 24),

            // TỪ VỰNG TRỌNG TÂM TRONG BÀI (Highlight Words)
            if (article.highlightWords.isNotEmpty) ...[
              Row(
                children: [
                  Icon(Icons.stars_rounded, color: Colors.amber.shade700, size: 22),
                  const SizedBox(width: 8),
                  const Text(
                    'Từ vựng trọng tâm trong bài',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: article.highlightWords.map((word) {
                  return ActionChip(
                    avatar: const Icon(Icons.search, size: 14, color: Color(0xFF4F46E5)),
                    label: Text(
                      word,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    backgroundColor: const Color(0xFFF8FAFC),
                    side: const BorderSide(color: Color(0xFFCBD5E1)),
                    onPressed: () {
                      final s = _findSentenceForWord(article.contentEn, word);
                      _onWordTapped(word, s);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 30),
            ],

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
