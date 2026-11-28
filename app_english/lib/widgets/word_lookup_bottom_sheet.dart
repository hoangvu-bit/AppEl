import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import '../theme/app_theme.dart';
import 'mascot_widget.dart';

class WordLookupBottomSheet extends StatefulWidget {
  final WordDefinition definition;
  final VoidCallback? onSavedChanged;

  const WordLookupBottomSheet({
    super.key,
    required this.definition,
    this.onSavedChanged,
  });

  static Future<void> show(
    BuildContext context,
    WordDefinition definition, {
    VoidCallback? onSavedChanged,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => WordLookupBottomSheet(
        definition: definition,
        onSavedChanged: onSavedChanged,
      ),
    );
  }

  @override
  State<WordLookupBottomSheet> createState() => _WordLookupBottomSheetState();
}

class _WordLookupBottomSheetState extends State<WordLookupBottomSheet> {
  late bool _isSaved;
  late bool _isMastered;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _isSaved = DictionaryService.instance.isWordSaved(widget.definition.word);
    _isMastered = DictionaryService.instance.isWordMastered(widget.definition.word);
  }

  Future<void> _toggleSave() async {
    if (_isSaving) return;
    HapticFeedback.lightImpact();
    setState(() => _isSaving = true);
    if (_isSaved) {
      await DictionaryService.instance.removeSavedWord(widget.definition.word);
      if (!mounted) return;
      setState(() => _isSaved = false);
    } else {
      await DictionaryService.instance.saveWord(widget.definition);
      if (!mounted) return;
      setState(() => _isSaved = true);
    }
    if (!mounted) return;
    setState(() => _isSaving = false);
    widget.onSavedChanged?.call();
  }

  Future<void> _toggleMastered() async {
    if (_isSaving) return;
    HapticFeedback.mediumImpact();
    final next = !_isMastered;
    setState(() => _isMastered = next);
    await DictionaryService.instance.setWordMastered(widget.definition.word, next);
    widget.onSavedChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final def = widget.definition;
    final screenHeight = MediaQuery.of(context).size.height;

    final String primaryContext = def.contextSentence.trim().isNotEmpty
        ? def.contextSentence.trim()
        : def.exampleEn.trim();
    final bool hasDistinctExtraExample = def.exampleEn.trim().isNotEmpty &&
        def.exampleEn.trim().toLowerCase() != primaryContext.toLowerCase();

    return Padding(
      padding: const EdgeInsets.only(top: 38),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            constraints: BoxConstraints(
              maxHeight: (screenHeight * 0.85 - 38).clamp(240.0, screenHeight),
            ),
            decoration: const BoxDecoration(
              color: AppColors.paper,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(
                top: BorderSide(color: AppColors.hairlineStrong, width: AppElevation.hairlineWidth),
                left: BorderSide(color: AppColors.hairlineStrong, width: AppElevation.hairlineWidth),
                right: BorderSide(color: AppColors.hairlineStrong, width: AppElevation.hairlineWidth),
              ),
              boxShadow: AppElevation.subtleAmbient,
            ),
            child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. HEADER: Drag Handle + Từ vựng + Từ loại + Phiên âm
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, AppSpacing.md, AppSpacing.xs),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.hairlineStrong,
                        borderRadius: AppRadius.fullPill,
                      ),
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  def.word,
                                  style: AppTypography.readerHeadline.copyWith(fontSize: 24),
                                ),
                                if (def.partOfSpeech.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentSoft,
                                      borderRadius: AppRadius.fullPill,
                                      border: Border.all(color: AppColors.accentBorder),
                                    ),
                                    child: Text(
                                      def.partOfSpeech.toLowerCase(),
                                      style: AppTypography.metaLabel.copyWith(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.accent,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            if (def.phonetic.isNotEmpty ||
                                (def.lemma.isNotEmpty &&
                                    def.lemma.toLowerCase() != def.word.toLowerCase())) ...[
                              const SizedBox(height: AppSpacing.xxs),
                              Wrap(
                                spacing: AppSpacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (def.phonetic.isNotEmpty)
                                    Text(
                                      def.phonetic,
                                      style: AppTypography.phonetic.copyWith(
                                        fontSize: 14,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  if (def.lemma.isNotEmpty &&
                                      def.lemma.toLowerCase() != def.word.toLowerCase())
                                    Text(
                                      '• gốc: ${def.lemma}',
                                      style: AppTypography.metaLabel.copyWith(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.accent,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, color: AppColors.muted),
                        splashRadius: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1, color: AppColors.hairline),
                ],
              ),
            ),

            // 2. NỘI DUNG: Nghĩa tiếng Việt + Câu ngữ cảnh chính xác trong bài báo
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: AppSpacing.cardPadding,
                      decoration: AppElevation.editorialCard(borderRadius: AppRadius.panel),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.translate_rounded,
                                size: 15,
                                color: AppColors.accent,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'NGHĨA TIẾNG VIỆT',
                                style: AppTypography.metaLabel.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.accent,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            def.meaningVi,
                            style: AppTypography.sectionTitle.copyWith(
                              fontSize: 16.5,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (primaryContext.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _buildContextSentenceCard(
                        def: def,
                        sentence: primaryContext,
                        extraVi: hasDistinctExtraExample ? '' : def.exampleVi,
                      ),
                    ],

                    if (hasDistinctExtraExample) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _buildContextSentenceCard(
                        def: def,
                        sentence: def.exampleEn.trim(),
                        extraVi: def.exampleVi,
                        isSecondaryExample: true,
                      ),
                    ],

                    const SizedBox(height: AppSpacing.sm),
                  ],
                ),
              ),
            ),

            // 3. HAI NÚT HÀNH ĐỘNG Ở ĐÁY: "Lưu để ôn" & "Đã thuộc"
            Container(
              padding: const EdgeInsets.fromLTRB(22, AppSpacing.xs, 22, 18),
              decoration: const BoxDecoration(
                color: AppColors.paper,
                border: Border(
                  top: BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        key: const ValueKey('sheet_save_to_review_button'),
                        onPressed: _isSaving ? null : _toggleSave,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.vocabLearningInk,
                                ),
                              )
                            : Icon(
                                _isSaved
                                    ? Icons.bookmark_added_rounded
                                    : Icons.bookmark_add_outlined,
                                size: 18,
                              ),
                        label: Text(
                          _isSaved ? 'Đã lưu để ôn' : 'Lưu để ôn',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          backgroundColor:
                              _isSaved ? AppColors.vocabLearningBg : AppColors.surface,
                          foregroundColor:
                              _isSaved ? AppColors.vocabLearningInk : AppColors.ink,
                          side: BorderSide(
                            color: _isSaved
                                ? AppColors.vocabLearningBorder
                                : AppColors.hairlineStrong,
                            width: AppElevation.hairlineWidth,
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: const RoundedRectangleBorder(borderRadius: AppRadius.panel),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        key: const ValueKey('sheet_mark_mastered_button'),
                        onPressed: _toggleMastered,
                        icon: Icon(
                          _isMastered
                              ? Icons.check_circle_rounded
                              : Icons.task_alt_rounded,
                          size: 18,
                        ),
                        label: Text(
                          _isMastered ? 'Đã thuộc ✓' : 'Đã thuộc',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              _isMastered ? AppColors.success : AppColors.accent,
                          foregroundColor: Colors.white,
                          elevation: AppElevation.none,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          shape: const RoundedRectangleBorder(borderRadius: AppRadius.panel),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
          const Positioned(
            top: -42,
            right: 52,
            child: IgnorePointer(
              child: MascotWidget(
                key: ValueKey('lookup_sheet_scoop_peek'),
                pose: ScoopPose.idle,
                mode: MascotMotionMode.peek,
                size: 80,
                peekHeightFactor: 0.54,
                semanticLabel: 'Scoop đang ló đầu giải thích từ vựng',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContextSentenceCard({
    required WordDefinition def,
    required String sentence,
    required String extraVi,
    bool isSecondaryExample = false,
  }) {
    final cleanTarget = def.word.replaceAll(RegExp(r"[^a-zA-Z0-9]"), "").toLowerCase();
    final cleanLemma = def.lemma.replaceAll(RegExp(r"[^a-zA-Z0-9]"), "").toLowerCase();
    final words = sentence.split(' ');

    return Container(
      width: double.infinity,
      padding: AppSpacing.cardPadding,
      decoration: AppElevation.tonalPanel(
        color: isSecondaryExample ? AppColors.successSoft : AppColors.paperAlt,
        borderColor: isSecondaryExample ? AppColors.successBorder : AppColors.hairline,
        borderRadius: AppRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isSecondaryExample
                    ? Icons.lightbulb_outline_rounded
                    : Icons.format_quote_rounded,
                size: 16,
                color: isSecondaryExample ? AppColors.success : AppColors.accent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isSecondaryExample ? 'VÍ DỤ BỔ SUNG' : 'NGỮ CẢNH TRONG BÀI BÁO',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.metaLabel.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: isSecondaryExample ? AppColors.success : AppColors.accent,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              if (def.sourceArticleTitle != null &&
                  def.sourceArticleTitle!.isNotEmpty &&
                  !isSecondaryExample)
                Container(
                  constraints: const BoxConstraints(maxWidth: 130),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: AppRadius.fullPill,
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: Text(
                    def.sourceArticleTitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.metaLabel.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),

          RichText(
            text: TextSpan(
              style: AppTypography.featuredQuote.copyWith(
                fontSize: 15,
                color: AppColors.ink,
                height: 1.52,
              ),
              children: words.map((w) {
                final cleanW = w.replaceAll(RegExp(r"[^a-zA-Z0-9]"), "").toLowerCase();
                final isMatch = cleanW == cleanTarget ||
                    (cleanLemma.isNotEmpty && cleanW == cleanLemma) ||
                    (cleanTarget.length >= 4 && cleanW.startsWith(cleanTarget));
                return TextSpan(
                  text: '$w ',
                  style: TextStyle(
                    fontWeight: isMatch ? FontWeight.w700 : FontWeight.w400,
                    color: isMatch
                        ? (isSecondaryExample ? AppColors.success : AppColors.vocabTargetInk)
                        : AppColors.ink,
                    backgroundColor: isMatch
                        ? (isSecondaryExample
                            ? AppColors.successBorder.withValues(alpha: 0.55)
                            : AppColors.vocabTargetBg)
                        : Colors.transparent,
                  ),
                );
              }).toList(),
            ),
          ),

          if (extraVi.isNotEmpty) ...[
            const SizedBox(height: 10),
            Divider(
              height: 1,
              color: isSecondaryExample ? AppColors.successBorder : AppColors.hairline,
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(
                    Icons.translate_rounded,
                    size: 14,
                    color: isSecondaryExample ? AppColors.success : AppColors.muted,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    extraVi,
                    style: AppTypography.bodyUi.copyWith(
                      fontSize: 13.5,
                      color: AppColors.inkSecondary,
                      height: 1.42,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
