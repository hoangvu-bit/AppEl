import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/article_service.dart';
import '../widgets/article_network_image.dart';
import 'article_reader_screen.dart';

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
  String _searchQuery = '';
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
                color: const Color(0xFFD97706).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.bookmark_rounded, color: Color(0xFFD97706), size: 22),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Bài Báo Đã Lưu',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  'Lưu trữ vĩnh viễn không bị xóa tự động theo chu kỳ',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // THANH TÌM KIẾM BÀI BÁO ĐÃ LƯU
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (val) {
                _searchQuery = val;
                _loadSavedArticles();
              },
              decoration: InputDecoration(
                hintText: 'Tìm kiếm trong danh sách bài đã lưu...',
                hintStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF94A3B8)),
                prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF64748B), size: 20),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          _searchQuery = '';
                          _loadSavedArticles();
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
          const Divider(height: 1, color: Color(0xFFE2E8F0)),

          // DANH SÁCH BÀI BÁO ĐÃ LƯU
          Expanded(
            child: FutureBuilder<List<Article>>(
              future: _articlesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: Color(0xFFD97706)),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 48, color: Colors.red),
                        const SizedBox(height: 12),
                        Text('Lỗi tải bài báo đã lưu: ${snapshot.error}'),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadSavedArticles,
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  );
                }

                final articles = (snapshot.data ?? []).toList();
                articles.sort((a, b) => b.sortDateTime.compareTo(a.sortDateTime));
                if (articles.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.bookmark_border_rounded,
                              size: 52,
                              color: Color(0xFFD97706),
                            ),
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Chưa có bài báo nào được lưu',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Bấm vào biểu tượng bookmark trên bất kỳ bài báo nào bạn thích để giữ lại đọc lâu dài. Bài đã lưu sẽ không bao giờ bị xóa tự động!',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.45),
                          ),
                          const SizedBox(height: 22),
                          if (widget.onNavigateToExplore != null)
                            ElevatedButton.icon(
                              onPressed: widget.onNavigateToExplore,
                              icon: const Icon(Icons.explore_rounded, size: 18),
                              label: const Text('Khám phá tin tức ngay'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF4F46E5),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async {
                    _loadSavedArticles();
                  },
                  color: const Color(0xFFD97706),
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

                                    // Footer thông tin (Ngày của bài báo - KHÔNG dùng phút đọc, số từ vựng hay, Nút bỏ lưu)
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
                                        // Nút Bỏ lưu / Bookmark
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
                                                        ? 'Đã lưu vào danh sách yêu thích!'
                                                        : 'Đã bỏ lưu bài báo (vẫn giữ ở tab Khám phá trong 3 ngày).',
                                                  ),
                                                  duration: const Duration(seconds: 2),
                                                  behavior: SnackBarBehavior.floating,
                                                  backgroundColor:
                                                      isNowB ? const Color(0xFF1E293B) : Colors.grey.shade800,
                                                ),
                                              );
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFEF3C7),
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: const [
                                                Icon(
                                                  Icons.bookmark_rounded,
                                                  size: 16,
                                                  color: Color(0xFFD97706),
                                                ),
                                                SizedBox(width: 3),
                                                Text(
                                                  'Đã lưu',
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: Color(0xFFB45309),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(
                                          Icons.arrow_forward_ios_rounded,
                                          size: 13,
                                          color: Color(0xFFD97706),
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

