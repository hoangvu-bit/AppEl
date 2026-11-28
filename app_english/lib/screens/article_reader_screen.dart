import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/article_service.dart';
import '../services/dictionary_service.dart';
import '../services/vocab_matcher_service.dart';
import '../theme/app_theme.dart';
import '../widgets/article_network_image.dart';
import '../widgets/end_of_article_practice_card.dart';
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
    // Ghi nhận thời điểm đọc bài để bảo vệ bài báo không bị xóa trong chu kỳ
    ArticleService.instance.markArticleOpened(_currentArticle.id);
    VocabMatcherService.instance.ensureNewsDecksIndexed();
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
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    }
  }

  Future<void> _onWordTapped(String word, String sentence) async {
    final def = await DictionaryService.instance.lookupWord(
      word,
      sentence: sentence,
      articleId: _currentArticle.id,
      category: _currentArticle.category,
    );

    if (!mounted) return;
    final enrichedDef = def.copyWith(
      contextSentence: sentence.trim().isNotEmpty ? sentence.trim() : def.contextSentence,
      sourceArticleTitle: _currentArticle.titleEn,
      sourceArticleId: _currentArticle.id,
    );
    await WordLookupBottomSheet.show(context, enrichedDef);
  }

  Future<void> _toggleBookmark() async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final isNowBookmarked = await ArticleService.instance.toggleBookmark(_currentArticle.id);
    if (!mounted) return;
    setState(() {
      _currentArticle = _currentArticle.copyWith(
        isBookmarked: isNowBookmarked,
        clearUnbookmarkedAt: isNowBookmarked,
      );
    });
    scaffoldMessenger.hideCurrentSnackBar();
    scaffoldMessenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isNowBookmarked ? Icons.bookmark_added_rounded : Icons.bookmark_remove_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: AppSpacing.xs),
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
        backgroundColor: isNowBookmarked ? AppColors.ink : AppColors.inkSecondary,
      ),
    );
  }

  Widget _buildLanguagePill() {
    return Container(
      height: 32,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: AppColors.paperAlt,
        borderRadius: AppRadius.fullPill,
        border: Border.all(color: AppColors.hairlineStrong, width: AppElevation.hairlineWidth),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildPillItem(
            label: 'EN',
            isActive: !_isVietnameseMode,
            onTap: () {
              if (_isVietnameseMode) {
                setState(() => _isVietnameseMode = false);
              }
            },
          ),
          _buildPillItem(
            label: 'VI',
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
        duration: AppMotion.fast,
        curve: AppMotion.enter,
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: isActive ? AppColors.surface : Colors.transparent,
          borderRadius: AppRadius.fullPill,
          border: isActive
              ? Border.all(color: AppColors.hairline, width: AppElevation.hairlineWidth)
              : null,
        ),
        child: Text(
          label,
          style: AppTypography.metaLabel.copyWith(
            fontSize: 11,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            color: isActive ? AppColors.ink : AppColors.muted,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final article = _currentArticle;
    final catColor = AppColors.forCategory(article.category);

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: CustomScrollView(
        slivers: [
          // Sleek Auto-Hiding Editorial SliverAppBar on Scroll
          SliverAppBar(
            floating: true,
            snap: true,
            pinned: false,
            elevation: AppElevation.none,
            scrolledUnderElevation: AppElevation.none,
            backgroundColor: AppColors.paper.withValues(alpha: 0.97),
            surfaceTintColor: Colors.transparent,
            leadingWidth: 40,
            leading: IconButton(
              padding: EdgeInsets.zero,
              tooltip: 'Quay lại',
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: AppColors.ink,
                size: 18,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            titleSpacing: 0,
            title: Text(
              article.category.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.metaLabel.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: catColor,
                letterSpacing: 0.7,
              ),
            ),
            actions: [
              IconButton(
                tooltip: _currentArticle.isBookmarked ? 'Bỏ lưu bài báo' : 'Lưu bài báo yêu thích',
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(34, 34),
                  padding: EdgeInsets.zero,
                ),
                icon: Icon(
                  _currentArticle.isBookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: _currentArticle.isBookmarked ? AppColors.warning : AppColors.inkSecondary,
                  size: 20,
                ),
                onPressed: _toggleBookmark,
              ),
              const SizedBox(width: 2),
              Center(child: _buildLanguagePill()),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Giảm cỡ chữ',
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(30, 30),
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(
                  Icons.text_decrease_rounded,
                  color: AppColors.inkSecondary,
                  size: 17,
                ),
                onPressed: () {
                  if (_fontSize > 14.0) {
                    setState(() => _fontSize -= 1.5);
                  }
                },
              ),
              IconButton(
                tooltip: 'Tăng cỡ chữ',
                style: IconButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(30, 30),
                  padding: EdgeInsets.zero,
                ),
                icon: const Icon(
                  Icons.text_increase_rounded,
                  color: AppColors.inkSecondary,
                  size: 17,
                ),
                onPressed: () {
                  if (_fontSize < 28.0) {
                    setState(() => _fontSize += 1.5);
                  }
                },
              ),
              const SizedBox(width: 8),
            ],
            bottom: const PreferredSize(
              preferredSize: Size.fromHeight(1),
              child: Divider(height: 1, color: AppColors.hairline),
            ),
          ),

          // Editorial Reader Body
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // CHẾ ĐỘ TIẾNG ANH (MẶC ĐỊNH)
                      if (!_isVietnameseMode) ...[
                        // Gợi ý chạm tra từ nhẹ nhàng trên nền giấy
                        Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 10,
                          ),
                          decoration: AppElevation.tonalPanel(
                            color: AppColors.accentSoft,
                            borderColor: AppColors.accentBorder,
                            borderRadius: AppRadius.panel,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.touch_app_rounded,
                                size: 17,
                                color: AppColors.accent,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Expanded(
                                child: Text(
                                  'Chạm bất kỳ từ nào để tra nghĩa · Xanh: từ mới · Vàng: đang ôn.',
                                  style: AppTypography.metaLabel.copyWith(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.accentHover,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Tiêu đề Serif nổi bật chuẩn biên tập
                        Text(
                          article.titleEn,
                          style: AppTypography.readerHeadline.copyWith(
                            fontSize: 26,
                            height: 1.24,
                          ),
                        ),

                        if (article.titleVi.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            article.titleVi,
                            style: AppTypography.subtitleTranslated.copyWith(
                              fontSize: 15,
                              height: 1.45,
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),

                        // Thanh Metadata bài viết (Ngày, Nguồn, Thời gian đọc)
                        _buildEditorialMetadataBar(article),
                        const SizedBox(height: AppSpacing.md),
                        const Divider(height: 1, color: AppColors.hairline),
                        const SizedBox(height: AppSpacing.lg),

                        // Ảnh bìa bài viết sắc nét (cacheWidth: 1080)
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.card,
                            border: Border.all(
                              color: AppColors.hairline,
                              width: AppElevation.hairlineWidth,
                            ),
                          ),
                          child: ArticleNetworkImage(
                            imageUrl: article.imageUrl,
                            category: article.category,
                            width: double.infinity,
                            height: 215,
                            fit: BoxFit.cover,
                            cacheWidth: 1080,
                            borderRadius: AppRadius.card,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // NỘI DUNG VĂN BẢN TIẾNG ANH (3-State Mastery Highlights + Anti-Clutter Cap)
                        InteractiveArticleText(
                          content: article.contentEn,
                          highlightWords: article.highlightWords,
                          fontSize: _fontSize,
                          lineSpacing: 1.72,
                          onWordTap: _onWordTapped,
                        ),

                        const SizedBox(height: AppSpacing.xl),

                        // END-OF-ARTICLE PRACTICE CARD (Thay thế danh sách chip từ vựng cũ)
                        EndOfArticlePracticeCard(article: article),
                      ]

                      // CHẾ ĐỘ TIẾNG VIỆT (TOÀN TRANG THUẦN VIỆT)
                      else ...[
                        if (_isTranslating) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xxl,
                              horizontal: AppSpacing.lg,
                            ),
                            decoration: AppElevation.editorialCard(borderRadius: AppRadius.card),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 34,
                                  height: 34,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    color: AppColors.accent,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.md),
                                Text(
                                  'Đang dịch toàn bài sang Tiếng Việt...',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.sectionTitle.copyWith(fontSize: 16),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Hệ thống đang bảo toàn trọn vẹn ngữ nghĩa và cấu trúc đoạn.',
                                  textAlign: TextAlign.center,
                                  style: AppTypography.metaLabel,
                                ),
                              ],
                            ),
                          ),
                        ] else ...[
                          Container(
                            margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 10,
                            ),
                            decoration: AppElevation.tonalPanel(
                              color: AppColors.successSoft,
                              borderColor: AppColors.successBorder,
                              borderRadius: AppRadius.panel,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.translate_rounded,
                                  size: 17,
                                  color: AppColors.success,
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Expanded(
                                  child: Text(
                                    'Bản dịch Tiếng Việt toàn trang • Dành cho việc đọc hiểu thư giãn.',
                                    style: AppTypography.metaLabel.copyWith(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.success,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          Text(
                            article.titleVi.isNotEmpty ? article.titleVi : article.titleEn,
                            style: AppTypography.readerHeadline.copyWith(
                              fontSize: 25,
                              height: 1.28,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),

                          Text(
                            article.titleEn,
                            style: AppTypography.subtitleTranslated.copyWith(
                              fontSize: 14.5,
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),

                          _buildEditorialMetadataBar(article),
                          const SizedBox(height: AppSpacing.md),
                          const Divider(height: 1, color: AppColors.hairline),
                          const SizedBox(height: AppSpacing.lg),

                          Container(
                            decoration: BoxDecoration(
                              borderRadius: AppRadius.card,
                              border: Border.all(
                                color: AppColors.hairline,
                                width: AppElevation.hairlineWidth,
                              ),
                            ),
                            child: ArticleNetworkImage(
                              imageUrl: article.imageUrl,
                              category: article.category,
                              width: double.infinity,
                              height: 215,
                              fit: BoxFit.cover,
                              cacheWidth: 1080,
                              borderRadius: AppRadius.card,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          ...article.contentVi
                              .split('\n\n')
                              .where((p) => p.trim().isNotEmpty)
                              .map((paragraph) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: AppSpacing.md),
                              child: SelectableText(
                                paragraph.trim(),
                                style: AppTypography.bodyReading.copyWith(
                                  fontSize: _fontSize,
                                  height: 1.74,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            );
                          }),
                        ],
                      ],

                      const SizedBox(height: AppSpacing.xxl),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditorialMetadataBar(Article article) {
    final isToday = article.formattedDate == 'Hôm nay';
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isToday ? Icons.fiber_new_rounded : Icons.calendar_today_rounded,
              size: 14,
              color: isToday ? AppColors.warning : AppColors.muted,
            ),
            const SizedBox(width: 5),
            Text(
              article.formattedDate,
              style: AppTypography.metaLabel.copyWith(
                fontSize: 12.5,
                fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                color: isToday ? AppColors.warning : AppColors.muted,
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.public_rounded, size: 14, color: AppColors.accent),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                'Nguồn: ${article.displaySourceName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.metaLabel.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent,
                ),
              ),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.schedule_rounded, size: 14, color: AppColors.muted),
            const SizedBox(width: 4),
            Text(
              '${article.estimatedReadingTime} phút đọc',
              style: AppTypography.metaLabel.copyWith(fontSize: 12.5),
            ),
          ],
        ),
      ],
    );
  }
}
