import 'package:flutter/material.dart';

/// Ảnh thu nhỏ bo góc 1:1 cho thẻ chủ đề từ vựng:
/// - Bo góc chuẩn (`borderRadius`), viền mảnh `outlineVariant` và đổ bóng nhẹ
/// - Hỗ trợ `errorBuilder` tự động lùi về icon Material cùng tông màu khi thiếu tệp ảnh
/// - Hiển thị huy hiệu dấu tích xanh ở góc dưới bên phải khi hoàn thành 100%
class TopicThumbnail extends StatelessWidget {
  final String? imageAsset;
  final IconData fallbackIcon;
  final Color accentColor;
  final double size;
  final double borderRadius;
  final bool isCompleted;

  const TopicThumbnail({
    super.key,
    required this.imageAsset,
    required this.fallbackIcon,
    required this.accentColor,
    this.size = 56,
    this.borderRadius = 12,
    this.isCompleted = false,
  });

  Widget _buildFallback(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withValues(alpha: 0.18),
            accentColor.withValues(alpha: 0.06),
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(
        fallbackIcon,
        color: isCompleted ? const Color(0xFF059669) : accentColor,
        size: size * 0.44,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasAsset = imageAsset != null && imageAsset!.trim().isNotEmpty;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: isCompleted
                    ? const Color(0xFF10B981).withValues(alpha: 0.6)
                    : colorScheme.outlineVariant,
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: colorScheme.shadow.withValues(alpha: 0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                (borderRadius - 1).clamp(0.0, borderRadius),
              ),
              child: hasAsset
                  ? Image.asset(
                      imageAsset!,
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      cacheWidth: 256,
                      errorBuilder: (context, error, stackTrace) =>
                          _buildFallback(context),
                    )
                  : _buildFallback(context),
            ),
          ),
          if (isCompleted)
            Positioned(
              right: -4,
              bottom: -4,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: const Color(0xFF059669),
                  shape: BoxShape.circle,
                  border: Border.all(color: colorScheme.surface, width: 2),
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 12,
                  color: Colors.white,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
