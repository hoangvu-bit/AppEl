import 'package:flutter/material.dart';
import '../services/article_service.dart';

/// Widget hiển thị ảnh bìa bài báo kèm HTTP headers giả lập trình duyệt,
/// hiệu ứng shimmer/tonal khi đang tải và fallback theo chủ đề khi lỗi hoặc offline.
class ArticleNetworkImage extends StatelessWidget {
  final String imageUrl;
  final String category;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final int? cacheWidth;

  const ArticleNetworkImage({
    super.key,
    required this.imageUrl,
    required this.category,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.cacheWidth,
  });

  static Map<String, String> buildImageHeaders(String url) {
    final headers = <String, String>{
      'User-Agent': ArticleService.browserHeaders['User-Agent'] ??
          'Mozilla/5.0 (Linux; Android 14; Pixel 8) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36',
      'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
      'Accept-Language': 'en-US,en;q=0.9',
    };
    final uri = Uri.tryParse(url);
    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      headers['Referer'] = '${uri.scheme}://${uri.host}/';
    }
    return headers;
  }

  List<Color> _gradientForCategory(String cat) {
    switch (cat.toLowerCase()) {
      case 'technology':
        return const [Color(0xFF312E81), Color(0xFF4F46E5)];
      case 'science':
        return const [Color(0xFF0C4A6E), Color(0xFF0284C7)];
      case 'world':
        return const [Color(0xFF064E3B), Color(0xFF059669)];
      case 'business':
        return const [Color(0xFF78350F), Color(0xFFD97706)];
      case 'lifestyle':
        return const [Color(0xFF881337), Color(0xFFE11D48)];
      default:
        return const [Color(0xFF1E293B), Color(0xFF475569)];
    }
  }

  IconData _iconForCategory(String cat) {
    switch (cat.toLowerCase()) {
      case 'technology':
        return Icons.memory_rounded;
      case 'science':
        return Icons.science_rounded;
      case 'world':
        return Icons.public_rounded;
      case 'business':
        return Icons.trending_up_rounded;
      case 'lifestyle':
        return Icons.spa_rounded;
      default:
        return Icons.newspaper_rounded;
    }
  }

  Widget _buildFallback() {
    final colors = _gradientForCategory(category);
    final icon = _iconForCategory(category);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: -18,
            bottom: -18,
            child: Icon(
              icon,
              size: 110,
              color: Colors.white.withValues(alpha: 0.10),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 28,
                  color: Colors.white.withValues(alpha: 0.92),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                category.isNotEmpty ? category.toUpperCase() : 'APPEL NEWS',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingPlaceholder() {
    return Container(
      width: width,
      height: height,
      color: const Color(0xFFE2E8F0),
      child: const Center(
        child: SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.2,
            color: Color(0xFF6366F1),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final trimmedUrl = imageUrl.trim();
    final isHttp = trimmedUrl.startsWith('https://') || trimmedUrl.startsWith('http://');

    Widget content;
    if (!isHttp) {
      content = _buildFallback();
    } else {
      content = Image.network(
        trimmedUrl,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: cacheWidth,
        headers: buildImageHeaders(trimmedUrl),
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _buildLoadingPlaceholder();
        },
        errorBuilder: (context, error, stackTrace) => _buildFallback(),
      );
    }

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: content,
      );
    }
    return content;
  }
}
