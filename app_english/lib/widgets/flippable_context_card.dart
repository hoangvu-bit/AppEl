import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/dictionary_service.dart';

/// Widget thẻ câu ngữ cảnh bài báo có hiệu ứng lật 3D (Flip Card) sang bản dịch tiếng Việt
class FlippableContextCard extends StatefulWidget {
  final String sentenceEn;
  final String? sentenceVi;
  final String targetWord;

  const FlippableContextCard({
    super.key,
    required this.sentenceEn,
    this.sentenceVi,
    required this.targetWord,
  });

  @override
  State<FlippableContextCard> createState() => _FlippableContextCardState();
}

class _FlippableContextCardState extends State<FlippableContextCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  String? _translationVi;
  bool _isLoading = false;

  String get _cleanSentence => widget.sentenceEn.replaceAll(RegExp(r'\s+'), ' ').trim();

  @override
  void initState() {
    super.initState();
    _translationVi = widget.sentenceVi;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic),
    );

    // Nếu chưa có bản dịch tiếng Việt của câu này, tự động nạp ngầm
    if (_translationVi == null || _translationVi!.trim().isEmpty) {
      _loadTranslation();
    }
  }

  @override
  void didUpdateWidget(covariant FlippableContextCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sentenceEn != widget.sentenceEn) {
      _translationVi = widget.sentenceVi;
      if (_controller.value > 0.5) {
        _controller.reverse();
      }
      if (_translationVi == null || _translationVi!.trim().isEmpty) {
        _loadTranslation();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadTranslation() async {
    final clean = _cleanSentence;
    if (!mounted || clean.isEmpty) return;
    setState(() => _isLoading = true);
    final res = await DictionaryService.instance.translateSentenceToVietnamese(clean);
    if (mounted) {
      setState(() {
        _translationVi = res;
        _isLoading = false;
      });
    }
  }

  void _flipCard() {
    HapticFeedback.lightImpact();
    if (_controller.isAnimating) return;

    if (_controller.value < 0.5) {
      // Đang ở mặt trước -> lật sang mặt sau
      if ((_translationVi == null || _translationVi!.isEmpty) && !_isLoading) {
        _loadTranslation();
      }
      _controller.forward();
    } else {
      // Đang ở mặt sau -> lật về mặt trước
      _controller.reverse();
    }
  }

  /// Trích xuất câu tiếng Anh với từ vựng được tô màu vàng nổi bật
  Widget _buildHighlightedSentence(String sentence, String targetWord) {
    if (sentence.isEmpty) return const SizedBox.shrink();

    final cleanTarget = targetWord.replaceAll(RegExp(r"[^a-zA-Z0-9]"), "").toLowerCase();
    final words = sentence.split(' ');

    return RichText(
      text: TextSpan(
        style: const TextStyle(
          fontSize: 14,
          color: Color(0xFF1E293B),
          height: 1.5,
          fontStyle: FontStyle.italic,
        ),
        children: words.map((w) {
          final cleanW = w.replaceAll(RegExp(r"[^a-zA-Z0-9]"), "").toLowerCase();
          final isMatch = cleanW == cleanTarget || (cleanTarget.length >= 4 && cleanW.startsWith(cleanTarget));
          return TextSpan(
            text: '$w ',
            style: TextStyle(
              fontWeight: isMatch ? FontWeight.w800 : FontWeight.w500,
              color: isMatch ? const Color(0xFFB45309) : const Color(0xFF1E293B),
              backgroundColor: isMatch ? const Color(0xFFFEF3C7) : Colors.transparent,
            ),
          );
        }).toList(),
      ),
    );
  }

  /// Mặt trước (Front): Câu trích xuất tiếng Anh từ bài báo
  Widget _buildFrontCard() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 110),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06D97706),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFDE68A),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.menu_book_rounded, size: 14, color: Color(0xFFB45309)),
              ),
              const SizedBox(width: 8),
              const Text(
                'TRÍCH XUẤT TỪ BÀI BÁO',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFB45309),
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.flip_to_back_rounded, size: 12, color: Color(0xFFB45309)),
                    SizedBox(width: 4),
                    Text(
                      'Lật dịch',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _buildHighlightedSentence(_cleanSentence, widget.targetWord),
          const SizedBox(height: 8),
          Row(
            children: const [
              Icon(Icons.touch_app_rounded, size: 12, color: Color(0xFFD97706)),
              SizedBox(width: 4),
              Text(
                'Chạm vào khung để lật mặt xem bản dịch tiếng Việt',
                style: TextStyle(
                  fontSize: 10.5,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFFB45309),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Mặt sau (Back): Bản dịch tiếng Việt của câu trích xuất
  Widget _buildBackCard() {
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 110),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF2FF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFC7D2FE), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x064F46E5),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFFC7D2FE),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.translate_rounded, size: 14, color: Color(0xFF4338CA)),
              ),
              const SizedBox(width: 8),
              const Text(
                'BẢN DỊCH TIẾNG VIỆT',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF4338CA),
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0E7FF),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFA5B4FC)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.flip_to_front_rounded, size: 12, color: Color(0xFF4338CA)),
                    SizedBox(width: 4),
                    Text(
                      'Lật lại',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF4338CA),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Row(
                children: const [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF4338CA)),
                  ),
                  SizedBox(width: 10),
                  Text(
                    'Đang biên dịch sang tiếng Việt...',
                    style: TextStyle(fontSize: 12.5, color: Color(0xFF4338CA), fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            )
          else
            Text(
              _translationVi ?? 'Chưa có bản dịch cho câu này.',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1E1B4B),
                height: 1.45,
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: const [
              Icon(Icons.touch_app_rounded, size: 12, color: Color(0xFF4338CA)),
              SizedBox(width: 4),
              Text(
                'Chạm vào khung để lật lại câu tiếng Anh gốc',
                style: TextStyle(
                  fontSize: 10.5,
                  fontStyle: FontStyle.italic,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF4338CA),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cleanSentence.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      onTap: _flipCard,
      child: AnimatedBuilder(
        animation: _animation,
        builder: (context, child) {
          final angle = _animation.value * math.pi;
          final isFront = _animation.value < 0.5;

          return Transform(
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0008) // Tinh chỉnh góc phối cảnh 3D mượt mà
              ..rotateY(angle),
            alignment: Alignment.center,
            child: isFront
                ? _buildFrontCard()
                : Transform(
                    transform: Matrix4.identity()..rotateY(math.pi), // Giữ chữ hiển thị đúng chiều không bị lộn ngược
                    alignment: Alignment.center,
                    child: _buildBackCard(),
                  ),
          );
        },
      ),
    );
  }
}
