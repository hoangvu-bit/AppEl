import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/dictionary_service.dart';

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
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _isSaved = DictionaryService.instance.isWordSaved(widget.definition.word);
  }

  Future<void> _toggleSave() async {
    setState(() => _isLoading = true);
    if (_isSaved) {
      await DictionaryService.instance.removeSavedWord(widget.definition.word);
      setState(() => _isSaved = false);
    } else {
      await DictionaryService.instance.saveWord(widget.definition);
      setState(() => _isSaved = true);
    }
    setState(() => _isLoading = false);
    widget.onSavedChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final def = widget.definition;
    final screenHeight = MediaQuery.of(context).size.height;

    return Container(
      constraints: BoxConstraints(
        maxHeight: screenHeight * 0.85,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: Colors.black12,
            blurRadius: 20,
            spreadRadius: 4,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. HEADER CỐ ĐỊNH: Drag Handle + Từ vựng + Phiên âm + Nút đóng
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 16, 8),
              child: Column(
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(10),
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
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    def.word,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF1E293B),
                                      letterSpacing: -0.5,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (def.partOfSpeech.isNotEmpty) ...[
                                  const SizedBox(width: 10),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEEF2FF),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: const Color(0xFFC7D2FE)),
                                    ),
                                    child: Text(
                                      def.partOfSpeech.toLowerCase(),
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF4F46E5),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            if (def.phonetic.isNotEmpty ||
                                (def.lemma.isNotEmpty && def.lemma.toLowerCase() != def.word.toLowerCase())) ...[
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  if (def.phonetic.isNotEmpty)
                                    Text(
                                      def.phonetic,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.grey.shade600,
                                        fontFamily: 'Courier',
                                      ),
                                    ),
                                  if (def.lemma.isNotEmpty && def.lemma.toLowerCase() != def.word.toLowerCase()) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      '• gốc: ${def.lemma}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF6366F1),
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close_rounded, color: Colors.grey),
                        splashRadius: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1, color: Color(0xFFF1F5F9)),
                ],
              ),
            ),

            // 2. PHẦN NỘI DUNG CUỘN (Scrollable Area) - Tuyệt đối không bao giờ bị Overflow
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nghĩa tiếng Việt
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: const [
                              Icon(Icons.translate_rounded, size: 16, color: Color(0xFF0EA5E9)),
                              SizedBox(width: 6),
                              Text(
                                'NGHĨA TIẾNG VIỆT',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0EA5E9),
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            def.meaningVi,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F172A),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),

                    // KHU VỰC VÍ DỤ MINH HỌA (DÒNG TRÊN: TIẾNG ANH NGẮN GỌN HIGHLIGHT - DÒNG DƯỚI: DỊCH TIẾNG VIỆT KÈM ICON)
                    if (def.exampleEn.isNotEmpty || def.contextSentence.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _buildExampleBox(def),
                    ],

                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),

            // 3. NÚT LƯU CỐ ĐỊNH Ở ĐÁY (Bottom Action Button)
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 8, 22, 18),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _toggleSave,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Icon(
                          _isSaved ? Icons.bookmark_added_rounded : Icons.bookmark_add_outlined,
                          size: 20,
                        ),
                  label: Text(
                    _isSaved ? 'ĐÃ LƯU VÀO SỔ TAY' : 'LƯU TỪ VỰNG NÀY',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isSaved ? const Color(0xFF059669) : const Color(0xFF4F46E5),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Khu vực hiển thị câu ví dụ ngắn 6-12 từ:
  /// - Dòng trên: Tiếng Anh ngắn gọn, highlight từ đang tra cứu
  /// - Dòng dưới: Bản dịch tiếng Việt kèm icon dịch thuật
  Widget _buildExampleBox(WordDefinition def) {
    final exampleEn = def.exampleEn.isNotEmpty ? def.exampleEn : def.contextSentence;
    final exampleVi = def.exampleVi;
    if (exampleEn.trim().isEmpty) return const SizedBox.shrink();

    final cleanTarget = def.word.replaceAll(RegExp(r"[^a-zA-Z0-9]"), "").toLowerCase();
    final words = exampleEn.split(' ');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFBBF7D0), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0615803D),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.lightbulb_outline_rounded, size: 15, color: Color(0xFF15803D)),
              ),
              const SizedBox(width: 8),
              const Text(
                'CÂU VÍ DỤ MINH HỌA',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF15803D),
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF86EFAC)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.check_circle_rounded, size: 12, color: Color(0xFF15803D)),
                    SizedBox(width: 4),
                    Text(
                      'Chuẩn ngữ cảnh',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Dòng trên: Câu ví dụ tiếng Anh ngắn gọn, làm nổi bật từ đang tra
          RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 14.5,
                color: Color(0xFF1E293B),
                height: 1.5,
                fontStyle: FontStyle.italic,
              ),
              children: words.map((w) {
                final cleanW = w.replaceAll(RegExp(r"[^a-zA-Z0-9]"), "").toLowerCase();
                final isMatch = cleanW == cleanTarget ||
                    (cleanTarget.length >= 4 && cleanW.startsWith(cleanTarget));
                return TextSpan(
                  text: '$w ',
                  style: TextStyle(
                    fontWeight: isMatch ? FontWeight.w800 : FontWeight.w500,
                    color: isMatch ? const Color(0xFF15803D) : const Color(0xFF1E293B),
                    backgroundColor: isMatch ? const Color(0xFFDCFCE7) : Colors.transparent,
                  ),
                );
              }).toList(),
            ),
          ),

          // Dòng dưới: Bản dịch tiếng Việt kèm icon dịch thuật nhỏ
          if (exampleVi.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Divider(height: 1, color: Color(0xFFDCFCE7)),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.translate_rounded, size: 14, color: Color(0xFF16A34A)),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    exampleVi,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Colors.grey.shade800,
                      height: 1.4,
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
