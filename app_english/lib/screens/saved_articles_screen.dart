import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';
import '../services/article_service.dart';
import '../theme/app_theme.dart';
import '../widgets/article_network_image.dart';
import '../widgets/mascot_widget.dart';
import 'article_reader_screen.dart';
import 'home_news_screen.dart';

class SavedArticlesScreen extends StatefulWidget {
  final VoidCallback? onNavigateToExplore;

  const SavedArticlesScreen({
    super.key,
    this.onNavigateToExplore,
  });

  @override
  State<SavedArticlesScreen> createState() => _SavedArticlesScreenState();
}

class _SavedArticlesScreenState extends State<SavedArticlesScreen> {
  static const List<String> _filterOptions = [
    'Tất cả',
    'Technology',
    'Science',
    'World',
    'Business',
    'Lifestyle',
  ];

  String _searchQuery = '';
  String _selectedFilter = 'Tất cả';
  final TextEditingController _searchController = TextEditingController();
  late Future<List<Article>> _articlesFuture;

  @override
  void initState() {
    super.initState();
    _loadSavedArticles();
    ArticleService.instance.articlesUpdateNotifier.addListener(_onArticlesUpdated);
  }

  @override
  void dispose() {
    ArticleService.instance.articlesUpdateNotifier.removeListener(_onArticlesUpdated);
    _searchController.dispose();
    super.dispose();
  }

  void _onArticlesUpdated() {
    if (mounted) {
      _loadSavedArticles();
    }
  }

  void _loadSavedArticles() {
    setState(() {
      _articlesFuture = ArticleService.instance.getArticles(
        category: 'Đã lưu',
        query: _searchQuery,
      );
    });
  }

  void _resetFilters() {
    HapticFeedback.selectionClick();
    _searchController.clear();
    setState(() {
      _searchQuery = '';
      _selectedFilter = 'Tất cả';
      _articlesFuture = ArticleService.instance.getArticles(
        category: 'Đã lưu',
        query: '',
      );
    });
  }

  Widget _buildEmptyState({
    required bool isFilteredEmpty,
  }) {
    final VoidCallback exploreAction = widget.onNavigateToExplore ??
        () => HomeNewsTabCoordinator.instance.openNewsCategory('All');

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl, vertical: AppSpacing.lg),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const MascotWidget(
              key: ValueKey('saved_articles_empty_scoop'),
              pose: ScoopPose.search,
              mode: MascotMotionMode.float,
              size: 116,
              floatAmplitude: 4.5,
              animateEntrance: true,
              semanticLabel: 'Scoop đang soi tìm bài báo đã lưu',
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              isFilteredEmpty
                  ? 'Scoop soi mãi không thấy bài phù hợp'
                  : 'Scoop soi mãi vẫn chưa thấy bài báo nào được lưu',
              textAlign: TextAlign.center,
              style: AppTypography.cardHeadline.copyWith(fontSize: 18.5),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              isFilteredEmpty
                  ? 'Thử đổi từ khóa tìm kiếm hoặc chọn chuyên mục khác để xem lại các bài viết đã lưu.'
                  : 'Bấm vào biểu tượng bookmark trên bất kỳ bài báo nào bạn thích để giữ lại đọc lâu dài. Bài đã lưu sẽ không bao giờ bị xóa tự động!',
              textAlign: TextAlign.center,
              style: AppTypography.bodyUi.copyWith(
                fontSize: 13.5,
                color: AppColors.muted,
                height: 1.55,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (isFilteredEmpty)
              OutlinedButton.icon(
                onPressed: _resetFilters,
                icon: const Icon(Icons.filter_alt_off_rounded, size: 17),
                label: const Text(
                  'Xóa bộ lọc hiện tại',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: AppControlStyles.secondaryOutlinedButton(
                  foregroundColor: AppColors.accent,
                  borderColor: AppColors.accentBorder,
                  borderRadius: AppRadius.fullPill,
                ),
              )
            else
              ElevatedButton.icon(
                key: const ValueKey('saved_articles_explore_cta'),
                onPressed: exploreAction,
                icon: const Icon(Icons.explore_outlined, size: 18),
                label: const Text(
                  'Khám phá tin tức ngay',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: AppControlStyles.primaryButton(
                  borderRadius: AppRadius.fullPill,
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.none,
        scrolledUnderElevation: AppElevation.none,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.warningSoft,
                borderRadius: AppRadius.panel,
                border: Border.all(
                  color: AppColors.warningBorder,
                  width: AppElevation.hairlineWidth,
                ),
              ),
              child: const Icon(
                Icons.bookmark_rounded,
                color: AppColors.warning,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bài Báo Đã Lưu',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.cardHeadline.copyWith(fontSize: 18),
                  ),
                  Text(
                    'Lưu trữ vĩnh viễn không bị xóa tự động theo chu kỳ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.metaLabel.copyWith(fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // THANH TÌM KIẾM + SEGMENTED PILL FILTER
          Container(
            color: AppColors.paper,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xxs,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (val) {
                    _searchQuery = val;
                    _loadSavedArticles();
                  },
                  style: AppTypography.bodyUi.copyWith(color: AppColors.ink),
                  decoration: InputDecoration(
                    hintText: 'Tìm kiếm trong danh sách bài đã lưu...',
                    hintStyle: AppTypography.bodyUi.copyWith(
                      fontSize: 13.5,
                      color: AppColors.mutedLight,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppColors.muted,
                      size: 20,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
                            onPressed: () {
                              _searchController.clear();
                              _searchQuery = '';
                              _loadSavedArticles();
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.paperAlt,
                    contentPadding: const EdgeInsets.symmetric(vertical: 11),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: AppRadius.fullPill,
                      borderSide: const BorderSide(
                        color: AppColors.hairline,
                        width: AppElevation.hairlineWidth,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: AppRadius.fullPill,
                      borderSide: const BorderSide(
                        color: AppColors.accent,
                        width: 1.3,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filterOptions.length,
                    separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
                    itemBuilder: (context, index) {
                      final cat = _filterOptions[index];
                      final isSelected = _selectedFilter == cat;
                      return _SavedSegmentPill(
                        label: cat,
                        selected: isSelected,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedFilter = cat);
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.hairline),

          // DANH SÁCH BÀI BÁO ĐÃ LƯU
          Expanded(
            child: FutureBuilder<List<Article>>(
              future: _articlesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.accent),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: AppSpacing.pageAll,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            size: 46,
                            color: AppColors.error,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Lỗi tải bài báo đã lưu: ${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyUi,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ElevatedButton(
                            onPressed: _loadSavedArticles,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final allSavedMatchingQuery = (snapshot.data ?? []).toList()
                  ..sort((a, b) => b.sortDateTime.compareTo(a.sortDateTime));

                final articles = _selectedFilter == 'Tất cả'
                    ? allSavedMatchingQuery
                    : allSavedMatchingQuery
                        .where((a) =>
                            a.category.trim().toLowerCase() ==
                            _selectedFilter.toLowerCase())
                        .toList();

                if (articles.isEmpty) {
                  final bool isFiltered =
                      _searchQuery.trim().isNotEmpty || _selectedFilter != 'Tất cả';
                  return _buildEmptyState(isFilteredEmpty: isFiltered);
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    _loadSavedArticles();
                  },
                  color: AppColors.accent,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.lg,
                    ),
                    itemCount: articles.length,
                    itemBuilder: (context, index) {
                      final article = articles[index];
                      final catColor = AppColors.forCategory(article.category);

                      return Container(
                        margin: const EdgeInsets.only(bottom: AppSpacing.md),
                        decoration: AppElevation.editorialCard(withSubtleLift: true),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ArticleReaderScreen(article: article),
                              ),
                            );
                          },
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Stack(
                                children: [
                                  ArticleNetworkImage(
                                    imageUrl: article.imageUrl,
                                    category: article.category,
                                    height: 168,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    cacheWidth: 600,
                                  ),
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            AppColors.ink.withValues(alpha: 0.25),
                                            Colors.transparent,
                                            AppColors.ink.withValues(alpha: 0.35),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: AppSpacing.sm,
                                    left: AppSpacing.sm,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.ink.withValues(alpha: 0.82),
                                            borderRadius: AppRadius.control,
                                          ),
                                          child: Text(
                                            '#${index + 1}',
                                            style: AppTypography.tabularNumeric.copyWith(
                                              color: Colors.white,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: catColor,
                                            borderRadius: AppRadius.control,
                                          ),
                                          child: Text(
                                            article.category.toUpperCase(),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (article.dateBadgeText != null)
                                    Positioned(
                                      top: AppSpacing.sm,
                                      right: AppSpacing.sm,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: article.dateBadgeText == 'HÔM NAY'
                                              ? AppColors.accent
                                              : AppColors.ink.withValues(alpha: 0.8),
                                          borderRadius: AppRadius.fullPill,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              article.dateBadgeText == 'HÔM NAY'
                                                  ? Icons.bolt_rounded
                                                  : Icons.history_rounded,
                                              size: 13,
                                              color: Colors.white,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              article.dateBadgeText!,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: 0.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Padding(
                                padding: AppSpacing.cardPadding,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      article.titleEn,
                                      style: AppTypography.cardHeadline.copyWith(fontSize: 17.5),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (article.titleVi.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        article.titleVi,
                                        style: AppTypography.subtitleTranslated.copyWith(fontSize: 13),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      article.contentEn,
                                      style: AppTypography.bodyUi.copyWith(
                                        fontSize: 13.5,
                                        color: AppColors.muted,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    const Divider(height: 1, color: AppColors.hairline),
                                    const SizedBox(height: AppSpacing.sm),
                                    Row(
                                      children: [
                                        Icon(
                                          article.formattedDate == 'Hôm nay'
                                              ? Icons.fiber_new_rounded
                                              : Icons.calendar_today_outlined,
                                          size: 14,
                                          color: article.formattedDate == 'Hôm nay'
                                              ? AppColors.accent
                                              : AppColors.muted,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          article.formattedDate,
                                          style: AppTypography.metaLabel.copyWith(
                                            fontWeight: article.formattedDate == 'Hôm nay'
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: article.formattedDate == 'Hôm nay'
                                                ? AppColors.accent
                                                : AppColors.muted,
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        const Icon(
                                          Icons.public_rounded,
                                          size: 14,
                                          color: AppColors.categoryScience,
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Text(
                                            'Nguồn: ${article.displaySourceName}',
                                            style: AppTypography.metaLabel.copyWith(
                                              color: AppColors.categoryScience,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.xs),
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () async {
                                            HapticFeedback.lightImpact();
                                            final isNowB = await ArticleService.instance
                                                .toggleBookmark(article.id);
                                            if (context.mounted) {
                                              ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                SnackBar(
                                                  content: Text(
                                                    isNowB
                                                        ? 'Đã lưu vào danh sách yêu thích!'
                                                        : 'Đã bỏ lưu bài báo (vẫn giữ ở tab Khám phá trong 3 ngày).',
                                                  ),
                                                  duration: const Duration(seconds: 2),
                                                  behavior: SnackBarBehavior.floating,
                                                  backgroundColor: AppColors.ink,
                                                ),
                                              );
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 9,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.warningSoft,
                                              borderRadius: AppRadius.control,
                                              border: Border.all(
                                                color: AppColors.warningBorder,
                                                width: AppElevation.hairlineWidth,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(
                                                  Icons.bookmark_rounded,
                                                  size: 15,
                                                  color: AppColors.warning,
                                                ),
                                                const SizedBox(width: 3),
                                                Text(
                                                  'Đã lưu',
                                                  style: AppTypography.metaLabel.copyWith(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: AppColors.warning,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 18,
                                          color: AppColors.muted,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SavedSegmentPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SavedSegmentPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: AppRadius.fullPill,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.fullPill,
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.tactile,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppColors.accent : AppColors.paperAlt,
            borderRadius: AppRadius.fullPill,
            border: Border.all(
              color: selected ? AppColors.accent : AppColors.hairline,
              width: AppElevation.hairlineWidth,
            ),
          ),
          child: Text(
            label,
            style: AppTypography.labelStrong.copyWith(
              fontSize: 12.5,
              color: selected ? Colors.white : AppColors.inkSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
