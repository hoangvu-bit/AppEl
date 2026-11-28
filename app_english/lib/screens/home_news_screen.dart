import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/article_service.dart';
import '../widgets/article_network_image.dart';
import 'article_reader_screen.dart';

class HomeNewsScreen extends StatefulWidget {
  const HomeNewsScreen({super.key});

  @override
  State<HomeNewsScreen> createState() => _HomeNewsScreenState();
}

class _HomeNewsScreenState extends State<HomeNewsScreen>
    with AutomaticKeepAliveClientMixin {
  String _selectedCategory = 'All';
  String _searchQuery = '';
  bool _isStreamingMore = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  bool get wantKeepAlive => true;

  final List<String> _categories = [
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
    _loadArticles();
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
          backgroundColor: const Color(0xFF475569),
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
        backgroundColor: fetched.isNotEmpty
            ? const Color(0xFF059669)
            : const Color(0xFF475569),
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
        backgroundColor: fetched.isNotEmpty
            ? const Color(0xFF059669)
            : const Color(0xFF475569),
      ),
    );
  }

  Color _getCategoryColor(String cat) {
    switch (cat.toLowerCase()) {
      case 'technology':
        return const Color(0xFF4F46E5); // Indigo
      case 'science':
        return const Color(0xFF0284C7); // Sky Blue
      case 'world':
        return const Color(0xFF059669); // Emerald
      case 'business':
        return const Color(0xFFD97706); // Amber
      case 'lifestyle':
        return const Color(0xFFE11D48); // Rose
      default:
        return const Color(0xFF475569); // Slate
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 1,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withAlpha(26),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.newspaper_rounded, color: Color(0xFF4F46E5), size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'Tin Tức & Báo Song Ngữ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.5,
                    ),
                  ),
                  Text(
                    'Đọc báo tiếng Anh chuẩn & Chạm tra từ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF64748B),
                    ),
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
                padding: const EdgeInsets.only(right: 12),
                child: Material(
                  color: isFetching
                      ? const Color(0xFFE2E8F0)
                      : const Color(0xFF4F46E5),
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    onTap: isFetching ? null : _reloadAllArticles,
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isFetching)
                            const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF4F46E5),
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
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isFetching
                                  ? const Color(0xFF475569)
                                  : Colors.white,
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
          // 1. THANH TÌM KIẾM BÀI BÁO
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                _searchQuery = val;
                _loadArticles();
              },
              decoration: InputDecoration(
                hintText: 'Tìm kiếm bài báo theo tiêu đề hoặc từ khóa...',
                hintStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF64748B), size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _searchQuery = '';
                          _loadArticles();
                        },
                      )
                    : null,
                filled: true,
                fillColor: const Color(0xFFF1F5F9),
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // 2. BỘ LỌC CHUYÊN MỤC (Category Filter Chips)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _categories.map((cat) {
                  final isSelected = _selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8.0),
                    child: ChoiceChip(
                      label: Text(
                        cat == 'All' ? 'Tất cả' : cat,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                          color: isSelected ? Colors.white : const Color(0xFF475569),
                        ),
                      ),
                      selected: isSelected,
                      selectedColor: const Color(0xFF1E293B),
                      backgroundColor: const Color(0xFFF1F5F9),
                      showCheckmark: false,
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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

          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // 3. THANH THÔNG BÁO ĐANG CẬP NHẬT TIN MỚI (NON-BLOCKING LAZY LOADER)
          ValueListenableBuilder<bool>(
            valueListenable: ArticleService.instance.isFetchingDaily,
            builder: (context, isFetching, child) {
              if (!isFetching) return const SizedBox.shrink();
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                color: const Color(0xFFEEF2FF),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF4F46E5),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _isStreamingMore
                          ? 'Đang săn thêm tin hot...'
                          : 'Đang cập nhật tin mới...',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF4F46E5),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // 4. DANH SÁCH BÀI BÁO (Article Cards)
          Expanded(
            child: FutureBuilder<List<Article>>(
              future: _articlesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFF4F46E5)),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 48, color: Colors.red),
                        const SizedBox(height: 12),
                        Text('Lỗi tải bài báo: ${snapshot.error}'),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadArticles,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  );
                }

                final articles = (snapshot.data ?? []).toList()
                  ..sort(ArticleService.compareArticlesByDateAndHot);
                if (articles.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(
                            Icons.article_outlined,
                            size: 56,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 14),
                          Text(
                            'Không tìm thấy bài báo nào.',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Hãy thử chọn chuyên mục khác hoặc kiểm tra lại kết nối mạng.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: _pullToRefreshNews,
                  color: const Color(0xFF4F46E5),
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    itemCount: articles.length,
                    itemBuilder: (context, index) {
                      final article = articles[index];
                      final catColor = _getCategoryColor(article.category);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x08000000),
                              blurRadius: 12,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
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
                              // Ảnh bìa + Badges (Đánh số #1, #2... + Danh mục + Hôm nay)
                              Stack(
                                children: [
                                  ArticleNetworkImage(
                                    imageUrl: article.imageUrl,
                                    category: article.category,
                                    height: 175,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    cacheWidth: 600,
                                  ),
                                  // Đánh số bài báo + Danh mục
                                  Positioned(
                                    top: 12,
                                    left: 12,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // Huy hiệu đánh số thứ tự bài báo (#1, #2, ...)
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF0F172A).withValues(alpha: 0.88),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(
                                              color: Colors.white.withValues(alpha: 0.35),
                                              width: 0.8,
                                            ),
                                          ),
                                          child: Text(
                                            '#${index + 1}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        // Thẻ danh mục
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                                          decoration: BoxDecoration(
                                            color: catColor,
                                            borderRadius: BorderRadius.circular(10),
                                            boxShadow: [
                                              BoxShadow(
                                                color: catColor.withAlpha(90),
                                                blurRadius: 6,
                                              ),
                                            ],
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
                                        if (article.hotScore >= 65) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Theme.of(context).colorScheme.primary,
                                              borderRadius: BorderRadius.circular(10),
                                              border: Border.all(
                                                color: Colors.white.withValues(alpha: 0.45),
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: const [
                                                Icon(
                                                  Icons.local_fire_department_rounded,
                                                  size: 12,
                                                  color: Colors.white,
                                                ),
                                                SizedBox(width: 3),
                                                Text(
                                                  'HOT',
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w900,
                                                    letterSpacing: 0.5,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  // Huy hiệu ngày xuất bản: "HÔM NAY" hoặc "HÔM QUA", xa hơn thì tự động biến mất
                                  if (article.dateBadgeText != null)
                                    Positioned(
                                      top: 12,
                                      right: 12,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                        decoration: BoxDecoration(
                                          gradient: article.dateBadgeText == 'HÔM NAY'
                                              ? const LinearGradient(
                                                  colors: [Color(0xFFEF4444), Color(0xFFF97316)],
                                                )
                                              : const LinearGradient(
                                                  colors: [Color(0xFF475569), Color(0xFF334155)],
                                                ),
                                          borderRadius: BorderRadius.circular(20),
                                          boxShadow: [
                                            BoxShadow(
                                              color: (article.dateBadgeText == 'HÔM NAY'
                                                      ? const Color(0xFFEF4444)
                                                      : const Color(0xFF334155))
                                                  .withAlpha(120),
                                              blurRadius: 6,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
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
                                  if (article.isBookmarked)
                                    Positioned(
                                      bottom: 12,
                                      right: 12,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFD97706),
                                          borderRadius: BorderRadius.circular(16),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(alpha: 0.25),
                                              blurRadius: 4,
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: const [
                                            Icon(Icons.bookmark_rounded, size: 12, color: Colors.white),
                                            SizedBox(width: 3),
                                            Text(
                                              'ĐÃ LƯU',
                                              style: TextStyle(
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

                              // Nội dung tóm tắt
                              Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Tiêu đề Tiếng Anh
                                    Text(
                                      article.titleEn,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                        height: 1.35,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (article.titleVi.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        article.titleVi,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey.shade600,
                                          fontStyle: FontStyle.italic,
                                          height: 1.3,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                    const SizedBox(height: 8),

                                    // Trích đoạn ngắn
                                    Text(
                                      article.contentEn,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: Color(0xFF64748B),
                                        height: 1.5,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 14),

                                    // Footer thông tin (Ngày của bài báo - KHÔNG dùng phút đọc, số từ vựng hay, Bookmark nhanh)
                                    Row(
                                      children: [
                                        Icon(
                                          article.formattedDate == 'Hôm nay'
                                              ? Icons.fiber_new_rounded
                                              : Icons.calendar_today_rounded,
                                          size: 14,
                                          color: article.formattedDate == 'Hôm nay'
                                              ? const Color(0xFFEA580C)
                                              : Colors.grey.shade600,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          article.formattedDate,
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: article.formattedDate == 'Hôm nay'
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: article.formattedDate == 'Hôm nay'
                                                ? const Color(0xFFEA580C)
                                                : Colors.grey.shade700,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        const Icon(Icons.public_rounded, size: 14, color: Color(0xFF0284C7)),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            'Nguồn: ${article.displaySourceName}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF0284C7),
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const Spacer(),
                                        // Nút Bookmark nhanh
                                        GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () async {
                                            final isNowB = await ArticleService.instance.toggleBookmark(article.id);
                                            if (context.mounted) {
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
                                                  backgroundColor: isNowB ? const Color(0xFF1E293B) : Colors.grey.shade800,
                                                ),
                                              );
                                            }
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                            child: Icon(
                                              article.isBookmarked ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                              size: 21,
                                              color: article.isBookmarked ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        const Icon(
                                          Icons.arrow_forward_ios_rounded,
                                          size: 13,
                                          color: Color(0xFF4F46E5),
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
