import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/article_service.dart';
import '../services/dictionary_service.dart';
import '../widgets/article_network_image.dart';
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
  late Article _currentArticle;
  double _fontSize = 18.0;
  bool _isVietnameseMode = false;
  bool _isTranslating = false;

  @override
  void initState() {
    super.initState();
    _currentArticle = widget.article;
    // Ghi nhận thời điểm đọc bài để bảo vệ bài báo không bị xóa trong 3-5 ngày
    ArticleService.instance.markArticleOpened(_currentArticle.id);
  }

  Future<void> _switchToVietnamese() async {
    setState(() {
      _isVietnameseMode = true;
    });

    final enTrim = _currentArticle.contentEn.trim();
    final viTrim = _currentArticle.contentVi.trim();
    final enParas = enTrim.split(RegExp(r'\n\n+')).where((p) => p.trim().isNotEmpty).length;
    final viParas = viTrim.split(RegExp(r'\n\n+')).where((p) => p.trim().isNotEmpty).length;

    // Kiểm tra chính xác xem bài báo đã có bản dịch Tiếng Việt ĐẦY ĐỦ TOÀN BÀI chưa:
    // - Bản dịch tiếng Việt phải tồn tại
    // - Độ dài tiếng Việt phải tương xứng với tiếng Anh (ít nhất 50% độ dài, không dùng mốc 150 ký tự!)
    // - Số đoạn văn tiếng Việt phải tương xứng với số đoạn văn tiếng Anh
    final bool isAlreadyComplete = viTrim.isNotEmpty &&
        (enTrim.length < 150 ? viTrim.length >= 20 : viTrim.length >= enTrim.length * 0.5) &&
        (enParas < 2 || viParas >= (enParas * 0.6).floor());

    if (!isAlreadyComplete && !_isTranslating) {
      setState(() {
        _isTranslating = true;
      });

      try {
        final updated = await ArticleService.instance.translateFullArticle(_currentArticle);
        if (mounted) {
          setState(() {
            _currentArticle = updated;
            _isTranslating = false;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _isTranslating = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Không thể dịch toàn bài: $e'),
              backgroundColor: Colors.red.shade700,
            ),
          );
        }
      }
    }
  }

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
      articleId: _currentArticle.id,
      category: _currentArticle.category,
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

  Widget _buildLanguagePill() {
    return Container(
      height: 34,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildPillItem(
            label: '🇬🇧 EN',
            isActive: !_isVietnameseMode,
            onTap: () {
              if (_isVietnameseMode) {
                setState(() => _isVietnameseMode = false);
              }
            },
          ),
          _buildPillItem(
            label: '🇻🇳 VI',
            isActive: _isVietnameseMode,
            onTap: () {
              if (!_isVietnameseMode) {
                _switchToVietnamese();
              }
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPillItem({
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.08),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            color: isActive ? const Color(0xFF1E293B) : const Color(0xFF64748B),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final article = _currentArticle;
    final catColor = _getCategoryColor(article.category);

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
          // Nút Bookmark / Lưu bài báo yêu thích
          IconButton(
            tooltip: _currentArticle.isBookmarked ? 'Bỏ lưu bài báo' : 'Lưu bài báo yêu thích',
            icon: Icon(
              _currentArticle.isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              color: _currentArticle.isBookmarked ? const Color(0xFFF59E0B) : const Color(0xFF475569),
              size: 23,
            ),
            onPressed: () async {
              final scaffoldMessenger = ScaffoldMessenger.of(context);
              final isNowBookmarked = await ArticleService.instance.toggleBookmark(_currentArticle.id);
              if (!mounted) return;
              setState(() {
                _currentArticle = _currentArticle.copyWith(
                  isBookmarked: isNowBookmarked,
                  clearUnbookmarkedAt: isNowBookmarked,
                );
              });
              scaffoldMessenger.showSnackBar(
                SnackBar(
                  content: Row(
                    children: [
                      Icon(
                        isNowBookmarked ? Icons.bookmark_added_rounded : Icons.bookmark_remove_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isNowBookmarked
                              ? 'Đã lưu vào danh sách yêu thích (Không bao giờ bị xóa tự động)!'
                              : 'Đã bỏ lưu bài báo (vẫn được giữ lại trong feed chính 3 ngày).',
                        ),
                      ),
                    ],
                  ),
                  duration: const Duration(seconds: 2),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: isNowBookmarked ? const Color(0xFF1E293B) : Colors.grey.shade800,
                ),
              );
            },
          ),
          // Segmented Pill Toggle: [ 🇬🇧 EN | 🇻🇳 VI ]
          Center(child: _buildLanguagePill()),
          const SizedBox(width: 4),
          // Giảm cỡ chữ
          IconButton(
            tooltip: 'Giảm cỡ chữ',
            icon: const Icon(Icons.text_decrease_rounded, color: Color(0xFF475569), size: 19),
            onPressed: () {
              if (_fontSize > 14.0) {
                setState(() => _fontSize -= 1.5);
              }
            },
          ),
          // Tăng cỡ chữ
          IconButton(
            tooltip: 'Tăng cỡ chữ',
            icon: const Icon(Icons.text_increase_rounded, color: Color(0xFF475569), size: 19),
            onPressed: () {
              if (_fontSize < 28.0) {
                setState(() => _fontSize += 1.5);
              }
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // CHẾ ĐỘ TIẾNG ANH (MẶC ĐỊNH)
            if (!_isVietnameseMode) ...[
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

              // Tiêu đề Tiếng Việt tóm tắt (nếu có)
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

              // Thông tin ngày xuất bản bài báo
              Row(
                children: [
                  Icon(
                    article.formattedDate == 'Hôm nay'
                        ? Icons.fiber_new_rounded
                        : Icons.calendar_today_rounded,
                    size: 14,
                    color: article.formattedDate == 'Hôm nay'
                        ? const Color(0xFFEA580C)
                        : const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    article.formattedDate,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: article.formattedDate == 'Hôm nay'
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: article.formattedDate == 'Hôm nay'
                          ? const Color(0xFFEA580C)
                          : const Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Icon(Icons.public_rounded, size: 14, color: Color(0xFF0284C7)),
                  const SizedBox(width: 4),
                  Text(
                    'Nguồn: ${article.displaySourceName}',
                    style: const TextStyle(fontSize: 12, color: Color(0xFF0284C7), fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Ảnh bài viết
              ArticleNetworkImage(
                imageUrl: article.imageUrl,
                category: article.category,
                width: double.infinity,
                height: 200,
                fit: BoxFit.cover,
                cacheWidth: 1080,
                borderRadius: BorderRadius.circular(16),
              ),
              const SizedBox(height: 20),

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
            ]

            // CHẾ ĐỘ TIẾNG VIỆT (TOÀN TRANG THUẦN VIỆT)
            else ...[
              if (_isTranslating) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(
                          strokeWidth: 3.5,
                          color: Color(0xFF4F46E5),
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Đang dịch toàn bài sang Tiếng Việt...',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Hệ thống đang bảo toàn trọn vẹn ngữ nghĩa và cấu trúc đoạn.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                // Banner thông báo Chế độ Đọc Tiếng Việt
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0FDF4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFBBF7D0)),
                  ),
                  child: Row(
                    children: const [
                      Icon(Icons.translate_rounded, size: 18, color: Color(0xFF16A34A)),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Bản dịch Tiếng Việt toàn trang • Dành cho việc đọc hiểu thư giãn.',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Tiêu đề Tiếng Việt
                Text(
                  article.titleVi.isNotEmpty ? article.titleVi : article.titleEn,
                  style: const TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    height: 1.35,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 8),

                // Tiêu đề Tiếng Anh phụ
                Text(
                  article.titleEn,
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                    fontStyle: FontStyle.italic,
                    height: 1.4,
                  ),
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
                const SizedBox(height: 24),

                // NỘI DUNG VĂN BẢN TIẾNG VIỆT TOÀN BỘ (DÀN TRANG ĐẸP MẮT, KHÔNG CẦN CHẠM TRA TỪ)
                ...article.contentVi
                    .split('\n\n')
                    .where((p) => p.trim().isNotEmpty)
                    .map((paragraph) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: SelectableText(
                      paragraph.trim(),
                      style: TextStyle(
                        fontSize: _fontSize,
                        color: const Color(0xFF1E293B),
                        height: 1.75,
                        letterSpacing: 0.15,
                      ),
                    ),
                  );
                }),
              ],
            ],

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}
