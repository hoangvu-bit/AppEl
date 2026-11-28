import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';
import '../services/article_service.dart';
import '../services/dictionary_service.dart';
import '../widgets/interactive_article_text.dart';
import '../widgets/word_lookup_bottom_sheet.dart';
import 'article_reader_screen.dart';

class UrlTranslatorScreen extends StatefulWidget {
  const UrlTranslatorScreen({super.key});

  @override
  State<UrlTranslatorScreen> createState() => _UrlTranslatorScreenState();
}

class _UrlTranslatorScreenState extends State<UrlTranslatorScreen> {
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _geminiKeyController = TextEditingController();
  String _selectedCategory = 'Technology';
  bool _showGeminiKeyField = false;

  final List<String> _categories = [
    'Technology',
    'Science',
    'World',
    'Business',
    'Lifestyle',
  ];

  final List<Map<String, String>> _sampleUrls = [
    {
      'label': 'VnExpress Khoa học',
      'url': 'https://vnexpress.net/khoa-hoc',
      'category': 'Technology',
    },
    {
      'label': 'Dân Trí Thế giới',
      'url': 'https://dantri.com.vn/the-gioi.htm',
      'category': 'World',
    },
    {
      'label': 'VietnamNet Đời sống',
      'url': 'https://vietnamnet.vn/doi-song',
      'category': 'Lifestyle',
    },
    {
      'label': 'Tuổi Trẻ Công nghệ',
      'url': 'https://tuoitre.vn/nhip-song-so.htm',
      'category': 'Technology',
    },
  ];

  bool _isLoading = false;
  String _loadingStep = '';
  Article? _translatedArticle;
  List<Article> _historyArticles = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _loadSavedGeminiKey();
  }

  @override
  void dispose() {
    _urlController.dispose();
    _geminiKeyController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedGeminiKey() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = prefs.getString('user_gemini_api_key') ?? '';
      if (mounted && key.isNotEmpty) {
        setState(() {
          _geminiKeyController.text = key;
        });
      }
    } catch (_) {}
  }

  Future<void> _saveGeminiKey(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_gemini_api_key', key.trim());
    } catch (_) {}
  }

  Future<void> _loadHistory() async {
    final list = await ArticleService.instance.getSavedCustomArticles();
    list.sort((a, b) => b.sortDateTime.compareTo(a.sortDateTime));
    if (mounted) {
      setState(() {
        _historyArticles = list;
      });
    }
  }

  Future<void> _deleteArticle(String id) async {
    await ArticleService.instance.deleteCustomArticle(id);
    if (_translatedArticle?.id == id) {
      setState(() {
        _translatedArticle = null;
      });
    }
    await _loadHistory();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã xóa bài báo khỏi lịch sử'), duration: Duration(seconds: 1)),
      );
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data != null && data.text != null && data.text!.isNotEmpty) {
      setState(() {
        _urlController.text = data.text!.trim();
      });
    }
  }

  Future<void> _startTranslation() async {
    var url = _urlController.text.trim();
    if (url.isNotEmpty && !url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'https://$url';
      _urlController.text = url;
    }
    final parsedUri = Uri.tryParse(url);
    if (url.isEmpty || parsedUri == null || !parsedUri.hasAuthority) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập đường dẫn URL hợp lệ (ví dụ: https://vnexpress.net/...)'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    // Ẩn bàn phím
    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _loadingStep = 'Đang cào dữ liệu từ trang báo...';
      _translatedArticle = null;
    });

    try {
      Future.delayed(const Duration(milliseconds: 1400), () {
        if (mounted && _isLoading) {
          setState(() {
            _loadingStep = 'AI đang biên dịch & trích xuất từ vựng...';
          });
        }
      });

      final geminiKey = _geminiKeyController.text.trim();
      if (geminiKey.isNotEmpty) {
        await _saveGeminiKey(geminiKey);
      }

      final article = await ArticleService.instance.translateUrl(
        url: url,
        category: _selectedCategory,
        geminiApiKey: geminiKey.isNotEmpty ? geminiKey : null,
      );

      if (mounted) {
        setState(() {
          _translatedArticle = article;
          _isLoading = false;
        });
        await _loadHistory();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎉 AI đã dịch xong và lưu bài báo thành công!'),
            backgroundColor: Color(0xFF16A34A),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Row(
              children: const [
                Icon(Icons.error_outline_rounded, color: Colors.redAccent),
                SizedBox(width: 8),
                Text('Lỗi Dịch Bài Báo', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            content: Text(
              '$e\n\n💡 Gợi ý:\n• Kiểm tra xem điện thoại của bạn đã bật Wi-Fi hoặc 4G/5G chưa.\n• Bạn có thể dán trực tiếp link bài viết cụ thể từ các báo (VnExpress, TechCrunch, The Guardian, Dân Trí, Tuổi Trẻ...).\n• Nếu muốn đồng bộ với MySQL trên máy tính, chạm vào biểu tượng kết nối ở góc phải trên cùng để nhập IP máy tính.',
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Đã hiểu'),
              ),
            ],
          ),
        );
      }
    }
  }

  Future<void> _showServerConfigDialog() async {
    final currentIp = await ArticleService.instance.getCustomBackendIp() ?? '';
    final ipController = TextEditingController(text: currentIp);

    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.wifi_rounded, color: Color(0xFF0284C7)),
            SizedBox(width: 8),
            Text('Kết nối Máy tính (Tùy chọn)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ứng dụng đã hỗ trợ chế độ Độc lập (Standalone) - tự động cào bài và dịch trực tiếp trên điện thoại không cần máy tính.',
              style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
            ),
            const SizedBox(height: 12),
            const Text(
              'Nếu bạn muốn kết nối với MySQL backend trên máy tính (cùng mạng Wi-Fi), hãy nhập địa chỉ IP của máy tính:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF334155)),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: ipController,
              decoration: InputDecoration(
                hintText: 'Ví dụ: 172.16.0.88',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await ArticleService.instance.setCustomBackendIp('');
            },
            child: const Text('Mặc định', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0284C7),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final newIp = ipController.text.trim();
              Navigator.pop(ctx);
              await ArticleService.instance.setCustomBackendIp(newIp);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Đã cập nhật IP máy tính thành công!')),
              );
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  void _onWordTapped(String word, String sentence) async {
    final def = await DictionaryService.instance.lookupWord(
      word,
      sentence: sentence,
      articleId: _translatedArticle?.id,
    );

    if (!mounted) return;
    WordLookupBottomSheet.show(context, def);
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
                color: const Color(0xFF0EA5E9).withAlpha(26),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.auto_awesome, color: Color(0xFF0284C7), size: 22),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Dịch Báo URL Bằng AI',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  'Nhập link báo tiếng Việt để tạo bài báo tiếng Anh',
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
        actions: [
          IconButton(
            icon: const Icon(Icons.wifi_rounded, color: Color(0xFF0284C7)),
            tooltip: 'Kết nối máy tính (Tùy chọn)',
            onPressed: _showServerConfigDialog,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. KHUNG NHẬP URL
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x06000000),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.link_rounded, size: 20, color: Color(0xFF0284C7)),
                      const SizedBox(width: 8),
                      const Text(
                        'URL BÀI BÁO TIẾNG VIỆT',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0284C7),
                          letterSpacing: 0.8,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _pasteFromClipboard,
                        icon: const Icon(Icons.content_paste_rounded, size: 16),
                        label: const Text('Dán URL', style: TextStyle(fontSize: 12.5)),
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFF0284C7),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  TextField(
                    controller: _urlController,
                    decoration: InputDecoration(
                      hintText: 'https://vnexpress.net/... hoặc dantri.com.vn...',
                      hintStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF94A3B8)),
                      filled: true,
                      fillColor: const Color(0xFFF1F5F9),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                      suffixIcon: _urlController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () => setState(() => _urlController.clear()),
                            )
                          : null,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Gợi ý nhanh các link báo mẫu
                  Row(
                    children: const [
                      Icon(Icons.flash_on_rounded, size: 14, color: Color(0xFFF59E0B)),
                      SizedBox(width: 4),
                      Text(
                        'Thử nhanh các trang báo uy tín:',
                        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF64748B)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _sampleUrls.map((s) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6.0),
                          child: ActionChip(
                            label: Text(s['label']!, style: const TextStyle(fontSize: 11.5, color: Color(0xFF0369A1))),
                            backgroundColor: const Color(0xFFE0F2FE),
                            side: BorderSide.none,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                            onPressed: () {
                              setState(() {
                                _urlController.text = s['url']!;
                                _selectedCategory = s['category']!;
                              });
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 14),

                  // Chọn Chủ đề
                  const Text(
                    'Chuyên mục bài báo:',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF475569)),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((cat) {
                        final isSelected = _selectedCategory == cat;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ChoiceChip(
                            label: Text(
                              cat,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? Colors.white : const Color(0xFF475569),
                              ),
                            ),
                            selected: isSelected,
                            selectedColor: const Color(0xFF0284C7),
                            backgroundColor: const Color(0xFFF1F5F9),
                            showCheckmark: false,
                            side: BorderSide.none,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            onSelected: (selected) {
                              if (selected) {
                                setState(() => _selectedCategory = cat);
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Nút tuỳ chọn Gemini API Key
                  InkWell(
                    onTap: () => setState(() => _showGeminiKeyField = !_showGeminiKeyField),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Icon(
                            _showGeminiKeyField ? Icons.expand_less : Icons.expand_more,
                            size: 18,
                            color: const Color(0xFF64748B),
                          ),
                          const SizedBox(width: 4),
                          const Text(
                            'Cài đặt Gemini API Key (Tùy chọn nâng cao)',
                            style: TextStyle(fontSize: 12, color: Color(0xFF64748B), fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_showGeminiKeyField) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: _geminiKeyController,
                      obscureText: true,
                      decoration: InputDecoration(
                        hintText: 'Nhập AIzaSy... (Nếu để trống sẽ dùng AI miễn phí mặc định)',
                        hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Nút Bắt đầu Biên dịch AI
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _startTranslation,
                      icon: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.auto_awesome_rounded, size: 20),
                      label: Text(
                        _isLoading ? _loadingStep : 'TẠO BÀI BÁO TIẾNG ANH',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0284C7),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2. KẾT QUẢ BÀI BÁO VỪA TẠO (NẾU CÓ)
            if (_translatedArticle != null) ...[
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 20),
                      SizedBox(width: 8),
                      Text(
                        'BÀI BÁO TIẾNG ANH VỪA TẠO',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF16A34A),
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ArticleReaderScreen(article: _translatedArticle!),
                        ),
                      );
                    },
                    icon: const Icon(Icons.fullscreen_rounded, size: 16),
                    label: const Text('Toàn màn hình', style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF4F46E5),
                      side: const BorderSide(color: Color(0xFFC7D2FE)),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFBAE6FD)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x06000000),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tiêu đề
                    Text(
                      _translatedArticle!.titleEn,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                        height: 1.35,
                      ),
                    ),
                    if (_translatedArticle!.titleVi.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        _translatedArticle!.titleVi,
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),

                    // Nhắc nhở chạm tra từ
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEEF2FF),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: const [
                          Icon(Icons.touch_app_rounded, size: 16, color: Color(0xFF4F46E5)),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Chạm vào bất kỳ từ nào để tra nghĩa & lưu từ vựng.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF3730A3),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Nội dung đọc có thể chạm vào từng từ
                    InteractiveArticleText(
                      content: _translatedArticle!.contentEn,
                      highlightWords: _translatedArticle!.highlightWords,
                      fontSize: 16,
                      onWordTap: _onWordTapped,
                    ),

                    const SizedBox(height: 16),
                    const Divider(height: 1, color: Color(0xFFE2E8F0)),
                    const SizedBox(height: 14),

                    // Nút lưu vào Trang chủ
                    Row(
                      children: [
                        const Icon(Icons.bookmark_added_rounded, size: 18, color: Color(0xFF16A34A)),
                        const SizedBox(width: 6),
                        const Text(
                          'Đã lưu vào Trang chủ & Máy',
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF16A34A)),
                        ),
                        const Spacer(),
                        ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ArticleReaderScreen(article: _translatedArticle!),
                              ),
                            );
                          },
                          icon: const Icon(Icons.chrome_reader_mode_rounded, size: 16),
                          label: const Text('Đọc chuyên sâu', style: TextStyle(fontSize: 13)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            // 3. LỊCH SỬ BÀI BÁO ĐÃ DỊCH TỪ URL
            const SizedBox(height: 30),
            Row(
              children: [
                const Icon(Icons.history_rounded, size: 20, color: Color(0xFF64748B)),
                const SizedBox(width: 8),
                const Text(
                  'LỊCH SỬ BÀI BÁO ĐÃ DỊCH',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF64748B),
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                Text(
                  '${_historyArticles.length} bài',
                  style: const TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                ),
              ],
            ),
            const SizedBox(height: 12),

            if (_historyArticles.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Center(
                  child: Column(
                    children: const [
                      Icon(Icons.link_off_rounded, size: 40, color: Colors.grey),
                      SizedBox(height: 8),
                      Text(
                        'Chưa có bài báo nào được dịch từ URL.',
                        style: TextStyle(fontSize: 13.5, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
              )
            else
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _historyArticles.length,
                itemBuilder: (context, idx) {
                  final art = _historyArticles[idx];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                      title: Text(
                        art.titleEn,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${art.formattedDate} • ${art.category}${art.titleVi.isNotEmpty ? ' • ${art.titleVi}' : ''}',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                            onPressed: () => _deleteArticle(art.id),
                          ),
                          const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
                        ],
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ArticleReaderScreen(article: art),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}
