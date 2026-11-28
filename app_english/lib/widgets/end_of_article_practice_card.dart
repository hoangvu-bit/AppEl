import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';
import '../screens/word_match_game_screen.dart';
import '../services/dictionary_service.dart';
import '../theme/app_theme.dart';
import 'interactive_article_text.dart';
import 'mascot_widget.dart';

/// Thẻ luyện tập cuối bài dùng chung cho cả [ArticleReaderScreen] và [UrlTranslatorScreen]:
/// - Tóm tắt số từ vựng trọng tâm của bài & tiến độ đã thuộc theo thời gian thực
/// - Nút "Ôn nhanh bằng Game Ghép Từ" tự động lấy từ của bài (bổ sung cùng chuyên mục nếu < 4 từ)
class EndOfArticlePracticeCard extends StatefulWidget {
  final Article article;

  const EndOfArticlePracticeCard({
    super.key,
    required this.article,
  });

  @override
  State<EndOfArticlePracticeCard> createState() =>
      _EndOfArticlePracticeCardState();
}

class _EndOfArticlePracticeCardState extends State<EndOfArticlePracticeCard> {
  bool _isPreparing = false;

  Future<void> _launchWordMatch(ArticleHighlightPlan plan) async {
    if (_isPreparing) return;
    HapticFeedback.lightImpact();
    setState(() => _isPreparing = true);

    try {
      final service = DictionaryService.instance;
      await service.init();

      final candidates = <WordDefinition>[];
      final unmasteredFirst = <WordDefinition>[];
      final masteredRest = <WordDefinition>[];

      for (final def in plan.orderedDefinitions) {
        if (def.meaningVi.trim().isEmpty ||
            def.meaningVi.toLowerCase().contains('đang cập nhật') ||
            def.meaningVi.toLowerCase().contains('chưa có bản dịch')) {
          continue;
        }
        if (service.isWordMastered(def.word)) {
          masteredRest.add(def);
        } else {
          unmasteredFirst.add(def);
        }
      }
      candidates.addAll(unmasteredFirst);
      candidates.addAll(masteredRest);

      // Nếu bài có ít hơn 4 từ hợp lệ, bổ sung thêm từ bộ từ vựng cùng chuyên mục
      var cleanPool = service.sanitizeQuizWords(candidates);
      if (cleanPool.length < 4) {
        final categoryWords =
            await service.loadTrackWords(widget.article.category.toLowerCase());
        cleanPool = service.sanitizeQuizWords([...cleanPool, ...categoryWords]);
      }
      if (cleanPool.length < 4) {
        final fallbackBank = await service.getQuizVocabBankWords();
        cleanPool = service.sanitizeQuizWords([...cleanPool, ...fallbackBank]);
      }

      if (!mounted) return;
      setState(() => _isPreparing = false);

      if (cleanPool.length < 2) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Chưa đủ từ vựng có nghĩa tiếng Việt để tạo màn chơi Ghép từ.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      final int targetPairs = math.min(cleanPool.length, 10);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => WordMatchGameScreen(
            source: WordMatchSource.combined,
            pairCount: targetPairs,
            difficulty: WordMatchDifficulty.standard,
            customWords: cleanPool,
            customTitle: widget.article.titleEn,
          ),
        ),
      );
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        setState(() => _isPreparing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: DictionaryService.instance,
      builder: (context, _) {
        final plan = InteractiveArticleText.buildHighlightPlan(
          content: widget.article.contentEn,
          explicitHighlightWords: widget.article.highlightWords,
        );
        final int totalFocusWords = plan.allTrackedBases.length;
        int masteredCount = 0;
        for (final word in plan.allTrackedBases) {
          if (DictionaryService.instance.isWordMastered(word)) {
            masteredCount++;
          }
        }
        final double progress =
            totalFocusWords == 0 ? 1.0 : (masteredCount / totalFocusWords).clamp(0.0, 1.0);

        return Container(
          key: const ValueKey('end_of_article_practice_card'),
          width: double.infinity,
          padding: AppSpacing.cardPadding,
          decoration: AppElevation.editorialCard(
            color: AppColors.surface,
            borderColor: AppColors.accentBorder,
            borderRadius: AppRadius.featureCard,
            withSubtleLift: true,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: progress >= 1.0
                          ? AppColors.successSoft
                          : AppColors.accentSoft,
                      borderRadius: AppRadius.panel,
                      border: Border.all(
                        color: progress >= 1.0
                            ? AppColors.successBorder
                            : AppColors.accentBorder,
                        width: AppElevation.hairlineWidth,
                      ),
                    ),
                    child: const MascotWidget(
                      key: ValueKey('end_of_article_scoop_avatar'),
                      pose: ScoopPose.celebrate,
                      mode: MascotMotionMode.interactiveTap,
                      size: 46,
                      semanticLabel: 'Scoop cổ vũ hoàn thành bài đọc',
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'HOÀN THÀNH BÀI ĐỌC',
                          style: AppTypography.metaLabel.copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppColors.accent,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Bài này có $totalFocusWords từ vựng trọng tâm · Bạn đã thuộc $masteredCount/$totalFocusWords',
                          style: AppTypography.labelStrong.copyWith(
                            fontSize: 14,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (totalFocusWords > 0) ...[
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: AppRadius.fullPill,
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 6,
                    backgroundColor: AppColors.paperAlt,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      progress >= 1.0 ? AppColors.success : AppColors.accent,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  key: const ValueKey('practice_article_word_match_button'),
                  onPressed: _isPreparing ? null : () => _launchWordMatch(plan),
                  icon: _isPreparing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.play_arrow_rounded, size: 22),
                  label: const Text(
                    'Ôn nhanh bằng Game Ghép Từ',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    elevation: AppElevation.none,
                    shape: const RoundedRectangleBorder(borderRadius: AppRadius.panel),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
