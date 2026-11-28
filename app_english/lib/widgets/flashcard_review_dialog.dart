import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';
import 'flippable_context_card.dart';

/// Dialog ôn tập Flashcard tương tác (dùng chung cho Sổ tay đọc báo & các bộ từ vựng TOEIC/Ngành nghề).
class FlashcardReviewDialog extends StatefulWidget {
  final List<WordDefinition> words;
  final String? title;

  const FlashcardReviewDialog({
    super.key,
    required this.words,
    this.title,
  });

  @override
  State<FlashcardReviewDialog> createState() => _FlashcardReviewDialogState();
}

class _FlashcardReviewDialogState extends State<FlashcardReviewDialog> {
  int _currentIndex = 0;
  bool _showBack = false;
  FlutterTts? _flutterTts;

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  Future<void> _initTts() async {
    if (_isTestBinding) return;
    try {
      final tts = FlutterTts();
      _flutterTts = tts;
      await tts.setLanguage('en-US');
      await tts.setSpeechRate(0.48);
      await tts.setVolume(1.0);
    } catch (_) {
      _flutterTts = null;
    }
  }

  Future<void> _speakWord(String word) async {
    if (_isTestBinding || _flutterTts == null || word.trim().isEmpty) return;
    try {
      await _flutterTts?.stop();
      await _flutterTts?.speak(word.trim());
    } catch (_) {}
  }

  @override
  void dispose() {
    try {
      _flutterTts?.stop();
    } catch (_) {}
    super.dispose();
  }

  void _nextCard() {
    if (_currentIndex < widget.words.length - 1) {
      setState(() {
        _currentIndex++;
        _showBack = false;
      });
    } else {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chúc mừng! Bạn đã hoàn thành lượt ôn tập từ vựng.'),
          backgroundColor: Color(0xFF059669),
        ),
      );
    }
  }

  void _prevCard() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
        _showBack = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.words.isEmpty) {
      return const SizedBox.shrink();
    }

    final currentWord = widget.words[_currentIndex];
    final String contextEn = currentWord.exampleEn.isNotEmpty
        ? currentWord.exampleEn
        : currentWord.contextSentence;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 20,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.title != null && widget.title!.isNotEmpty)
                          Text(
                            widget.title!,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        Text(
                          'Thẻ ${_currentIndex + 1} / ${widget.words.length}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF059669),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AnimatedBuilder(
                    animation: DictionaryService.instance,
                    builder: (context, _) {
                      final isMastered =
                          DictionaryService.instance.isWordMastered(currentWord.word);
                      return InkWell(
                        onTap: () =>
                            DictionaryService.instance.toggleWordMastered(currentWord.word),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isMastered
                                ? const Color(0xFFECFDF5)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isMastered
                                  ? const Color(0xFF10B981)
                                  : const Color(0xFFCBD5E1),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isMastered
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                size: 15,
                                color: isMastered
                                    ? const Color(0xFF059669)
                                    : const Color(0xFF64748B),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isMastered ? 'Đã thuộc' : 'Đánh dấu thuộc',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: isMastered
                                      ? const Color(0xFF059669)
                                      : const Color(0xFF475569),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20, color: Colors.grey),
                    onPressed: () => Navigator.pop(context),
                    splashRadius: 18,
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Thẻ từ vựng chính (chạm để lật xem nghĩa tiếng Việt)
              GestureDetector(
                onTap: () => setState(() => _showBack = !_showBack),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 165),
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: _showBack ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: _showBack ? const Color(0xFF6EE7B7) : const Color(0xFFE2E8F0),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!_showBack) ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.touch_app_rounded, size: 16, color: Color(0xFF64748B)),
                            SizedBox(width: 4),
                            Text(
                              'Chạm thẻ để xem nghĩa tiếng Việt',
                              style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                currentWord.word,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              onPressed: () => _speakWord(currentWord.word),
                              icon: const Icon(
                                Icons.volume_up_rounded,
                                color: Color(0xFF4F46E5),
                                size: 22,
                              ),
                              tooltip: 'Phát âm',
                            ),
                          ],
                        ),
                        if (currentWord.phonetic.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            currentWord.phonetic,
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.grey.shade600,
                              fontFamily: 'Courier',
                            ),
                          ),
                        ],
                      ] else ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFFD1FAE5),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            currentWord.partOfSpeech.isNotEmpty
                                ? currentWord.partOfSpeech.toUpperCase()
                                : 'NGHĨA',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF065F46),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          currentWord.meaningVi,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF065F46),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          currentWord.word,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF475569),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              // Thẻ lật ngữ cảnh 3D (FlippableContextCard)
              if (contextEn.isNotEmpty) ...[
                const SizedBox(height: 12),
                FlippableContextCard(
                  sentenceEn: contextEn,
                  sentenceVi: currentWord.exampleVi.isNotEmpty
                      ? currentWord.exampleVi
                      : null,
                  targetWord: currentWord.word,
                ),
              ],
              const SizedBox(height: 18),

              // Nút chuyển thẻ
              Row(
                children: [
                  if (_currentIndex > 0)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _prevCard,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF4F46E5),
                          side: const BorderSide(color: Color(0xFFC7D2FE)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        child: const Text('Từ trước',
                            style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  if (_currentIndex > 0) const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _nextCard,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF059669),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      child: Text(
                        _currentIndex < widget.words.length - 1
                            ? 'Từ tiếp theo'
                            : 'Hoàn thành',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
