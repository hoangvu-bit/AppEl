import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/article_service.dart';
import '../services/dictionary_service.dart';
import '../services/vocab_matcher_service.dart';
import '../theme/app_theme.dart';
import '../widgets/article_network_image.dart';
import 'article_reader_screen.dart';

/// Điều phối viên nhẹ giúp chuyển sang tab Khám phá báo và lọc sẵn theo chuyên mục
/// từ bất kỳ màn hình nào (ví dụ từ Bộ từ vựng Chuyên mục).
class HomeNewsTabCoordinator extends ChangeNotifier {
  static final HomeNewsTabCoordinator instance = HomeNewsTabCoordinator._internal();
  HomeNewsTabCoordinator._internal();

  bool _isShellAttached = false;
  String? _requestedCategory;
  int _requestVersion = 0;

  bool get isShellAttached => _isShellAttached;
  String? get requestedCategory => _requestedCategory;
  int get requestVersion => _requestVersion;

  void attachShell() {
    _isShellAttached = true;
  }

  void detachShell() {
    _isShellAttached = false;
  }

  /// Chuẩn hóa tên chuyên mục từ vựng/tin tức sang đúng bộ lọc của HomeNewsScreen.
  static String normalizeCategoryFilter(String rawCategory) {
    switch (rawCategory.trim().toLowerCase()) {
      case 'technology':
        return 'Technology';
      case 'science':
        return 'Science';
      case 'world':
        return 'World';
      case 'business':
        return 'Business';
      case 'lifestyle':
        return 'Lifestyle';
      default:
        return 'All';
    }
  }

  void openNewsCategory(String rawCategory) {
    _requestedCategory = normalizeCategoryFilter(rawCategory);
    _requestVersion++;
    notifyListeners();
  }
}

class HomeNewsScreen extends StatefulWidget {
  final String? initialCategory;

  const HomeNewsScreen({
    super.key,
    this.initialCategory,
  });

  @override
  State<HomeNewsScreen> createState() => _HomeNewsScreenState();
}

class _HomeNewsScreenState extends State<HomeNewsScreen>
    with AutomaticKeepAliveClientMixin {
  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _isStreamingMore = false;
  int _handledNavVersion = 0;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _feedScrollController = ScrollController();
  final Map<String, ArticleReadinessReport> _readinessCache = {};

  @override
  bool get wantKeepAlive => true;

  final List<String> _categories = const [
    'All',
    'Technology',
    'Science',
    'World',
    'Business',
    'Lifestyle',
  ];

  late Future<List<Article>> _articlesFuture;

  @override
  void initState() {
    super.initState();
    if (widget.initialCategory != null && widget.initialCategory!.trim().isNotEmpty) {
      final normalized =
          HomeNewsTabCoordinator.normalizeCategoryFilter(widget.initialCategory!);
      if (_categories.contains(normalized)) {
        _selectedCategory = normalized;
      }
    }
    _handledNavVersion = HomeNewsTabCoordinator.instance.requestVersion;
    _loadArticles();
    ArticleService.instance.articlesUpdateNotifier.addListener(_onArticlesUpdated);
    DictionaryService.instance.addListener(_onDictionaryUpdated);
    HomeNewsTabCoordinator.instance.addListener(_onExternalNavigationRequest);
    _warmUpVocabMatcherIndex();
  }

  @override
  void didUpdateWidget(covariant HomeNewsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategory != oldWidget.initialCategory &&
        widget.initialCategory != null) {
      final normalized =
          HomeNewsTabCoordinator.normalizeCategoryFilter(widget.initialCategory!);
      if (_categories.contains(normalized) && _selectedCategory != normalized) {
        _selectedCategory = normalized;
        _loadArticles();
      }
    }
  }

  @override
  void dispose() {
    ArticleService.instance.articlesUpdateNotifier.removeListener(_onArticlesUpdated);
    DictionaryService.instance.removeListener(_onDictionaryUpdated);
    HomeNewsTabCoordinator.instance.removeListener(_onExternalNavigationRequest);
    _searchController.dispose();
    _feedScrollController.dispose();
    super.dispose();
  }

  Future<void> _warmUpVocabMatcherIndex() async {
    try {
      await VocabMatcherService.instance.ensureNewsDecksIndexed();
      if (!mounted) return;
      setState(() {
        _readinessCache.clear();
      });
    } catch (_) {}
  }

  void _onDictionaryUpdated() {
    if (!mounted) return;
    setState(() {
      _readinessCache.clear();
    });
  }

  void _onExternalNavigationRequest() {
    final coordinator = HomeNewsTabCoordinator.instance;
    if (!mounted || coordinator.requestVersion == _handledNavVersion) return;
    _handledNavVersion = coordinator.requestVersion;
    final target = coordinator.requestedCategory;
    if (target == null || !_categories.contains(target)) return;
    setState(() {
      _selectedCategory = target;
    });
    _loadArticles();
    if (_feedScrollController.hasClients) {
      _feedScrollController.animateTo(
        0,
        duration: AppMotion.normal,
        curve: AppMotion.enter,
      );
    }
  }

  ArticleReadinessReport _readinessFor(Article article) {
    return _readinessCache.putIfAbsent(
      article.id,
      () => VocabMatcherService.instance.analyzeArticle(article.contentEn),
    );
  }

  void _onArticlesUpdated() {
    if (mounted) {
      _readinessCache.clear();
      _loadArticles();
    }
  }

  void _loadArticles() {
    setState(() {
      _articlesFuture = ArticleService.instance.getArticles(
        category: _selectedCategory,
        query: _searchQuery,
      );
    });
  }

  Future<void> _pullToRefreshNews() async {
    if (ArticleService.instance.isFetchingDaily.value) return;
    if (mounted) {
      setState(() => _isStreamingMore = false);
    }
    final fetched = await ArticleService.instance.fetchDailyArticles(
      force: false,
      forceRefresh: false,
      onBatchReady: (batch, {required isFinal}) {
        if (!mounted) return;
        if (!isFinal && batch.isNotEmpty) {
          setState(() => _isStreamingMore = true);
          _loadArticles();
        } else if (isFinal) {
          setState(() => _isStreamingMore = false);
          _loadArticles();
        }
      },
    );
    if (!mounted) return;
    setState(() => _isStreamingMore = false);
    _loadArticles();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (ArticleService.instance.lastFetchSkippedByCooldown) {
      final mins = ArticleService.instance.lastFetchMinutesAgo;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tin tức đã mới nhất (cập nhật $mins phút trước)'),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.ink,
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          fetched.isNotEmpty
              ? 'Đã cập nhật ${fetched.length} bài báo mới nhất!'
              : 'Chưa thể tải thêm tin mới. Đang hiển thị các bài đã lưu.',
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: fetched.isNotEmpty ? AppColors.success : AppColors.inkSecondary,
      ),
    );
  }

  Future<void> _reloadAllArticles() async {
    if (ArticleService.instance.isFetchingDaily.value) return;
    if (mounted) {
      setState(() => _isStreamingMore = false);
    }
    await ArticleService.instance.clearRejectedUrls();
    await ArticleService.instance.clearCachedArticles(
      keepBookmarks: true,
      keepGracePeriod: true,
      hideBundledFallback: true,
    );
    if (!mounted) return;
    _loadArticles();

    final fetched = await ArticleService.instance.fetchDailyArticles(
      force: true,
      forceRefresh: true,
      onBatchReady: (batch, {required isFinal}) {
        if (!mounted) return;
        if (!isFinal && batch.isNotEmpty) {
          setState(() => _isStreamingMore = true);
          _loadArticles();
        } else if (isFinal) {
          setState(() => _isStreamingMore = false);
          _loadArticles();
        }
      },
    );
    if (!mounted) return;
    if (fetched.isEmpty) {
      await ArticleService.instance.clearCachedArticles(
        keepBookmarks: true,
        keepGracePeriod: true,
        hideBundledFallback: false,
      );
    }
    if (!mounted) return;
    setState(() => _isStreamingMore = false);
    _loadArticles();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          fetched.isNotEmpty
              ? 'Đã tải lại toàn bộ ${fetched.length} bài báo mới nhất!'
              : 'Chưa thể tải thêm tin mới. Đang hiển thị các bài đã lưu.',
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: fetched.isNotEmpty ? AppColors.success : AppColors.inkSecondary,
      ),
    );
  }

  Future<void> _handleBookmarkToggle(Article article) async {
    final isNowB = await ArticleService.instance.toggleBookmark(article.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isNowB
              ? 'Đã lưu vào danh sách yêu thích (Không bao giờ bị xóa tự động)!'
              : 'Đã bỏ lưu bài báo (vẫn được giữ lại trong feed chính 3 ngày).',
        ),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        backgroundColor: isNowB ? AppColors.ink : AppColors.inkSecondary,
      ),
    );
  }

  void _openArticleReader(Article article) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ArticleReaderScreen(article: article),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        elevation: AppElevation.none,
        scrolledUnderElevation: AppElevation.none,
        titleSpacing: AppSpacing.md,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.xs),
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: AppRadius.panel,
                border: Border.all(color: AppColors.accentBorder, width: AppElevation.hairlineWidth),
              ),
              child: const Icon(
                Icons.menu_book_rounded,
                color: AppColors.accent,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tin Tức & Báo Song Ngữ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.cardHeadline.copyWith(fontSize: 18),
                  ),
                  Text(
                    'Đọc báo tiếng Anh chuẩn & Chạm tra từ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.metaLabel.copyWith(fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: ArticleService.instance.isFetchingDaily,
            builder: (context, isFetching, _) {
              return Padding(
                padding: const EdgeInsets.only(right: AppSpacing.md),
                child: Material(
                  color: isFetching ? AppColors.paperAlt : AppColors.accent,
                  borderRadius: AppRadius.fullPill,
                  child: InkWell(
                    onTap: isFetching ? null : _reloadAllArticles,
                    borderRadius: AppRadius.fullPill,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.sm,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.fullPill,
                        border: isFetching
                            ? Border.all(color: AppColors.hairlineStrong, width: AppElevation.hairlineWidth)
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isFetching)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.accent,
                              ),
                            )
                          else
                            const Icon(
                              Icons.refresh_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          const SizedBox(width: 5),
                          Text(
                            isFetching ? 'Đang tải...' : 'Tải lại',
                            style: AppTypography.labelStrong.copyWith(
                              fontSize: 12.5,
                              color: isFetching ? AppColors.inkSecondary : Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 1. THANH TÌM KIẾM BÀI BÁO (Editorial Search Bar)
          Container(
            color: AppColors.paper,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
            ),
            child: TextField(
              controller: _searchController,
              style: AppTypography.bodyUi.copyWith(color: AppColors.ink),
              onChanged: (val) {
                _searchQuery = val;
                _loadArticles();
              },
              decoration: InputDecoration(
                hintText: 'Tìm kiếm bài báo theo tiêu đề hoặc từ khóa...',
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
                        icon: const Icon(Icons.clear_rounded, size: 18, color: AppColors.muted),
                        onPressed: () {
                          _searchController.clear();
                          _searchQuery = '';
                          _loadArticles();
                        },
                      )
                    : null,
                filled: true,
                fillColor: AppColors.paperAlt,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: AppRadius.panel,
                  borderSide: const BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadius.panel,
                  borderSide: const BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadius.panel,
                  borderSide: const BorderSide(color: AppColors.accent, width: 1.4),
                ),
              ),
            ),
          ),

          // 2. BỘ LỌC CHUYÊN MỤC (Editorial Category Pills)
          Container(
            color: AppColors.paper,
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xxs,
              AppSpacing.md,
              AppSpacing.sm,
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _categories.map((cat) {
                  final isSelected = _selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: ChoiceChip(
                      key: ValueKey('home_category_chip_$cat'),
                      label: Text(
                        cat == 'All' ? 'Tất cả' : cat,
                        style: AppTypography.metaLabel.copyWith(
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? Colors.white : AppColors.inkSecondary,
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: AppColors.ink,
                      backgroundColor: AppColors.paperAlt,
                      showCheckmark: false,
                      side: BorderSide(
                        color: isSelected ? AppColors.ink : AppColors.hairline,
                        width: AppElevation.hairlineWidth,
                      ),
                      shape: const RoundedRectangleBorder(borderRadius: AppRadius.fullPill),
                      onSelected: (selected) {
                        if (selected) {
                          setState(() {
                            _selectedCategory = cat;
                          });
                          _loadArticles();
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const Divider(height: 1, color: AppColors.hairline),

          // 3. THANH TRẠNG THÁI STREAMING TIN MỚI (Non-Blocking)
          ValueListenableBuilder<bool>(
            valueListenable: ArticleService.instance.isFetchingDaily,
            builder: (context, isFetching, child) {
              if (!isFetching) return const SizedBox.shrink();
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                decoration: const BoxDecoration(
                  color: AppColors.accentSoft,
                  border: Border(
                    bottom: BorderSide(color: AppColors.accentBorder, width: AppElevation.hairlineWidth),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      _isStreamingMore
                          ? 'Đang săn thêm tin hot...'
                          : 'Đang cập nhật tin mới...',
                      style: AppTypography.metaLabel.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentHover,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // 4. DANH SÁCH BÀI BÁO (Hero Story #1 + Airy Editorial Feed)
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
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline_rounded, size: 48, color: AppColors.error),
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            'Lỗi tải bài báo: ${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: AppTypography.bodyUi,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          ElevatedButton(
                            onPressed: _loadArticles,
                            child: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final articles = (snapshot.data ?? []).toList()
                  ..sort(ArticleService.compareArticlesByDateAndHot);
                if (articles.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.md),
                            decoration: BoxDecoration(
                              color: AppColors.paperAlt,
                              shape: BoxShape.circle,
                              border: Border.all(color: AppColors.hairline),
                            ),
                            child: const Icon(
                              Icons.article_outlined,
                              size: 40,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            'Không tìm thấy bài báo nào.',
                            style: AppTypography.sectionTitle,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Hãy thử chọn chuyên mục khác hoặc kiểm tra lại kết nối mạng.',
                            textAlign: TextAlign.center,
                            style: AppTypography.metaLabel.copyWith(height: 1.45),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _pullToRefreshNews,
                  color: AppColors.accent,
                  backgroundColor: AppColors.surface,
                  child: ListView.separated(
                    controller: _feedScrollController,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.xl,
                    ),
                    itemCount: articles.length,
                    separatorBuilder: (context, index) => Padding(
                      padding: EdgeInsets.symmetric(
                        vertical: index == 0 ? AppSpacing.md : AppSpacing.sm,
                      ),
                      child: const Divider(height: 1, color: AppColors.hairline),
                    ),
                    itemBuilder: (context, index) {
                      final article = articles[index];
                      if (index == 0) {
                        return _buildHeroArticleCard(article);
                      }
                      return _buildEditorialListCard(article, index);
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

  /// Thẻ Hero nổi bật cho bài báo top/mới nhất với lớp phủ gradient đáy và chữ Serif biên tập.
  Widget _buildHeroArticleCard(Article article) {
    final catColor = AppColors.forCategory(article.category);

    return Container(
      decoration: AppElevation.editorialCard(
        borderRadius: AppRadius.featureCard,
        withSubtleLift: true,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: AppColors.surface,
        child: InkWell(
          onTap: () => _openArticleReader(article),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Ảnh bìa khổ lớn + Subtle bottom gradient scrim + Crisp Serif Headline
              SizedBox(
                height: 224,
                width: double.infinity,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ArticleNetworkImage(
                      imageUrl: article.imageUrl,
                      category: article.category,
                      height: 224,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      cacheWidth: 600,
                    ),
                    // Subtle bottom gradient scrim cho chữ trắng sắc nét chuẩn editorial
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0.0, 0.38, 0.72, 1.0],
                            colors: [
                              Colors.black.withValues(alpha: 0.16),
                              Colors.transparent,
                              AppColors.ink.withValues(alpha: 0.72),
                              AppColors.ink.withValues(alpha: 0.92),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Top Badges: #1 + Category + HOT + Date
                    Positioned(
                      top: AppSpacing.sm,
                      left: AppSpacing.sm,
                      right: AppSpacing.sm,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppColors.ink.withValues(alpha: 0.85),
                                    borderRadius: AppRadius.control,
                                    border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
                                  ),
                                  child: Text(
                                    'TOP #1',
                                    style: AppTypography.tabularNumeric.copyWith(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: catColor,
                                    borderRadius: AppRadius.control,
                                  ),
                                  child: Text(
                                    article.category.toUpperCase(),
                                    style: AppTypography.metaLabel.copyWith(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                ),
                                if (article.hotScore >= 65)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: AppColors.accent,
                                      borderRadius: AppRadius.control,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.local_fire_department_rounded,
                                          size: 12,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          'HOT',
                                          style: AppTypography.metaLabel.copyWith(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (article.dateBadgeText != null) ...[
                            const SizedBox(width: 6),
                            _buildDateBadge(article.dateBadgeText!),
                          ],
                        ],
                      ),
                    ),
                    // Bottom Headline over scrim
                    Positioned(
                      left: AppSpacing.md,
                      right: AppSpacing.md,
                      bottom: AppSpacing.md,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            article.titleEn,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.readerHeadline.copyWith(
                              fontSize: 21,
                              height: 1.24,
                              color: Colors.white,
                            ),
                          ),
                          if (article.titleVi.isNotEmpty) ...[
                            const SizedBox(height: 5),
                            Text(
                              article.titleVi,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.subtitleTranslated.copyWith(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.86),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Editorial Excerpt & Readiness Pill & Metadata Footer
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      article.contentEn,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.bodyUi.copyWith(
                        fontSize: 13.5,
                        color: AppColors.muted,
                        height: 1.48,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    _buildReadinessPill(article),
                    const SizedBox(height: AppSpacing.sm),
                    const Divider(height: 1, color: AppColors.hairline),
                    const SizedBox(height: AppSpacing.xs),
                    _buildArticleFooterRow(article),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Thẻ bài báo trong danh sách thoáng đãng kiểu Apple News / Medium:
  /// Tiêu đề Serif bên trái + Thumbnail bo góc 1:1 bên phải + đường viền hairline 1px.
  Widget _buildEditorialListCard(Article article, int index) {
    final catColor = AppColors.forCategory(article.category);

    return Container(
      decoration: AppElevation.editorialCard(borderRadius: AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: AppColors.surface,
        child: InkWell(
          onTap: () => _openArticleReader(article),
          child: Padding(
            padding: AppSpacing.cardPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Metadata Top Bar (#Index • Category • HOT • Date Badge)
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            '#${index + 1}',
                            style: AppTypography.tabularNumeric.copyWith(
                              fontSize: 12,
                              color: AppColors.muted,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: catColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              article.category.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.metaLabel.copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: catColor,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                          if (article.hotScore >= 65) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.accentSoft,
                                borderRadius: AppRadius.control,
                                border: Border.all(color: AppColors.accentBorder),
                              ),
                              child: Text(
                                'HOT',
                                style: AppTypography.metaLabel.copyWith(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.accent,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (article.dateBadgeText != null) ...[
                      const SizedBox(width: AppSpacing.xs),
                      _buildDateBadge(article.dateBadgeText!, compact: true),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),

                // 2. Editorial Split Row: Serif Title & Subtitle (left) + 100x100 Thumbnail (right)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            article.titleEn,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.cardHeadline.copyWith(
                              fontSize: 16.5,
                              height: 1.28,
                            ),
                          ),
                          if (article.titleVi.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              article.titleVi,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.subtitleTranslated.copyWith(fontSize: 12.5),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Text(
                            article.contentEn,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.bodyUi.copyWith(
                              fontSize: 13,
                              color: AppColors.muted,
                              height: 1.42,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          _buildReadinessPill(article),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: AppRadius.panel,
                            border: Border.all(
                              color: AppColors.hairline,
                              width: AppElevation.hairlineWidth,
                            ),
                          ),
                          child: ArticleNetworkImage(
                            imageUrl: article.imageUrl,
                            category: article.category,
                            width: 102,
                            height: 102,
                            fit: BoxFit.cover,
                            cacheWidth: 600,
                            borderRadius: AppRadius.panel,
                          ),
                        ),
                        if (article.isBookmarked)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.all(4),
                              decoration: const BoxDecoration(
                                color: AppColors.warning,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.bookmark_rounded,
                                size: 12,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: AppSpacing.sm),
                const Divider(height: 1, color: AppColors.hairline),
                const SizedBox(height: AppSpacing.xs),

                // 3. Clean Editorial Footer Row
                _buildArticleFooterRow(article),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Pill nhỏ gọn hiển thị mức độ sẵn sàng đọc hiểu ("Reading Readiness") tính từ VocabMatcherService.
  Widget _buildReadinessPill(Article article) {
    if (article.contentEn.trim().isEmpty) return const SizedBox.shrink();
    final report = _readinessFor(article);
    if (report.totalLexicalWords <= 0) return const SizedBox.shrink();

    final int pct = report.readinessPercent.round();
    final int newWords = report.targetCount;
    final String summaryText;
    if (newWords > 0) {
      summaryText = 'Hiểu ~$pct% · $newWords từ mới';
    } else if (report.learningCount > 0) {
      summaryText = 'Hiểu ~$pct% · ${report.learningCount} đang ôn';
    } else {
      summaryText = 'Hiểu ~$pct% · Sẵn sàng đọc';
    }

    final bool isHighReadiness = pct >= 90 && newWords <= 2;
    final Color bg = isHighReadiness ? AppColors.successSoft : AppColors.paperAlt;
    final Color border = isHighReadiness ? AppColors.successBorder : AppColors.hairline;
    final Color fg = isHighReadiness ? AppColors.success : AppColors.inkSecondary;

    return Container(
      key: ValueKey('readiness_pill_${article.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullPill,
        border: Border.all(color: border, width: AppElevation.hairlineWidth),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isHighReadiness ? Icons.auto_awesome_rounded : Icons.menu_book_outlined,
            size: 12,
            color: fg,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              summaryText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.metaLabel.copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateBadge(String badgeText, {bool compact = false}) {
    final isToday = badgeText == 'HÔM NAY';
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 2.5 : 4,
      ),
      decoration: BoxDecoration(
        color: isToday ? AppColors.warningSoft : AppColors.paperAlt,
        borderRadius: AppRadius.fullPill,
        border: Border.all(
          color: isToday ? AppColors.warningBorder : AppColors.hairlineStrong,
          width: AppElevation.hairlineWidth,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isToday ? Icons.bolt_rounded : Icons.history_rounded,
            size: compact ? 11 : 12.5,
            color: isToday ? AppColors.warning : AppColors.muted,
          ),
          const SizedBox(width: 3),
          Text(
            badgeText,
            style: AppTypography.metaLabel.copyWith(
              color: isToday ? AppColors.warning : AppColors.inkSecondary,
              fontSize: compact ? 9.5 : 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildArticleFooterRow(Article article) {
    final isToday = article.formattedDate == 'Hôm nay';
    return Row(
      children: [
        Icon(
          isToday ? Icons.fiber_new_rounded : Icons.calendar_today_rounded,
          size: 13.5,
          color: isToday ? AppColors.warning : AppColors.muted,
        ),
        const SizedBox(width: 4),
        Text(
          article.formattedDate,
          style: AppTypography.metaLabel.copyWith(
            fontSize: 12,
            fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
            color: isToday ? AppColors.warning : AppColors.muted,
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        const Icon(Icons.public_rounded, size: 13.5, color: AppColors.accent),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            'Nguồn: ${article.displaySourceName}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.metaLabel.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.accent,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _handleBookmarkToggle(article),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Icon(
              article.isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              size: 20,
              color: article.isBookmarked ? AppColors.warning : AppColors.mutedLight,
            ),
          ),
        ),
        const SizedBox(width: 2),
        const Icon(
          Icons.arrow_forward_ios_rounded,
          size: 12.5,
          color: AppColors.muted,
        ),
      ],
    );
  }
}
