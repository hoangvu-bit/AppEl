import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

class InteractiveArticleText extends StatefulWidget {
  final String content;
  final List<String> highlightWords;
  final double fontSize;
  final double lineSpacing;
  final void Function(String word, String sentence) onWordTap;

  const InteractiveArticleText({
    super.key,
    required this.content,
    required this.onWordTap,
    this.highlightWords = const [],
    this.fontSize = 17.5,
    this.lineSpacing = 1.7,
  });

  @override
  State<InteractiveArticleText> createState() => _InteractiveArticleTextState();
}

class _InteractiveArticleTextState extends State<InteractiveArticleText> {
  String? _selectedWord;
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  /// Trích xuất đúng 1 câu duy nhất chứa từ đang xét (dừng ở dấu chấm, chấm hỏi, chấm than hoặc xuống dòng)
  String _extractSentence(String fullText, int tokenStart, int tokenEnd) {
    if (fullText.isEmpty || tokenStart < 0 || tokenEnd > fullText.length) {
      return '';
    }

    int start = tokenStart;
    while (start > 0) {
      final prevChar = fullText[start - 1];
      if (prevChar == '.' || prevChar == '?' || prevChar == '!' || prevChar == '\n' || prevChar == '\r') {
        break;
      }
      start--;
    }

    int end = tokenEnd;
    while (end < fullText.length) {
      final nextChar = fullText[end];
      if (nextChar == '.' || nextChar == '?' || nextChar == '!' || nextChar == '\n' || nextChar == '\r') {
        end++;
        break;
      }
      end++;
    }

    var result = fullText.substring(start, end).replaceAll(RegExp(r'\s+'), ' ').trim();
    // Giới hạn độ dài tối đa cho 1 câu ngữ cảnh (tránh câu tràng giang đại hải)
    if (result.length > 220) {
      result = '${result.substring(0, 217)}...';
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();

    // Chuẩn hóa danh sách từ vựng trọng tâm về chữ thường
    final highlightSet = widget.highlightWords.map((w) => w.toLowerCase().trim()).toSet();

    // Phân tách bài báo thành các đoạn văn (paragraphs)
    final paragraphs = widget.content.split(RegExp(r'\n+'));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: paragraphs.map((para) {
        if (para.trim().isEmpty) return const SizedBox.shrink();

        final spans = <InlineSpan>[];
        // Regex tách từ (word tokens) và ký tự phân cách (dấu câu, khoảng trắng)
        final regex = RegExp(r"([a-zA-Z0-9'-]+)|([^a-zA-Z0-9'-]+)");
        final matches = regex.allMatches(para);

        for (final match in matches) {
          final token = match.group(0)!;
          final isWord = RegExp(r"^[a-zA-Z0-9'-]+$").hasMatch(token);

          if (!isWord) {
            // Dấu câu hoặc khoảng trắng
            spans.add(
              TextSpan(
                text: token,
                style: TextStyle(
                  fontSize: widget.fontSize,
                  height: widget.lineSpacing,
                  color: const Color(0xFF2C3E50),
                  fontFamily: 'Roboto',
                ),
              ),
            );
          } else {
            // Đây là một từ có thể bấm
            final cleanWord = token.replaceAll(RegExp(r"^[^a-zA-Z0-9]+|[^a-zA-Z0-9]+$"), "").toLowerCase();
            final isHighlight = highlightSet.contains(cleanWord);
            final isCurrentlySelected = _selectedWord != null && _selectedWord!.toLowerCase() == token.toLowerCase();

            final matchStart = match.start;
            final matchEnd = match.end;
            final recognizer = TapGestureRecognizer()
              ..onTap = () {
                setState(() {
                  _selectedWord = token;
                });
                final sentence = _extractSentence(para, matchStart, matchEnd);
                widget.onWordTap(token, sentence);
              };
            _recognizers.add(recognizer);

            spans.add(
              TextSpan(
                text: token,
                recognizer: recognizer,
                style: TextStyle(
                  fontSize: widget.fontSize,
                  height: widget.lineSpacing,
                  color: isCurrentlySelected
                      ? const Color(0xFF9C4100)
                      : (isHighlight ? const Color(0xFF1565C0) : const Color(0xFF2C3E50)),
                  fontWeight: isHighlight || isCurrentlySelected ? FontWeight.w700 : FontWeight.w400,
                  backgroundColor: isCurrentlySelected
                      ? const Color(0xFFFFF3CD) // Highlight vàng nhạt khi đang chọn
                      : (isHighlight ? const Color(0xFFE3F2FD) : Colors.transparent),
                  decoration: isHighlight ? TextDecoration.underline : TextDecoration.none,
                  decorationStyle: TextDecorationStyle.dotted,
                  decorationColor: const Color(0xFF1976D2),
                  decorationThickness: 2.0,
                ),
              ),
            );
          }
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 18.0),
          child: SelectableText.rich(
            TextSpan(children: spans),
            style: TextStyle(
              fontSize: widget.fontSize,
              height: widget.lineSpacing,
            ),
          ),
        );
      }).toList(),
    );
  }
}
