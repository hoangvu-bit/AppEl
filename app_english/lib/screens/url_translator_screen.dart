import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/app_models.dart';
import '../services/article_service.dart';
import '../services/dictionary_service.dart';
import '../services/rss_article_resolver.dart';
import '../theme/app_theme.dart';
import '../widgets/end_of_article_practice_card.dart';
import '../widgets/interactive_article_text.dart';
import '../widgets/mascot_widget.dart';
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

  final List<String> _categories = const [
    'Technology',
    'Science',
    'World',
    'Business',
    'Lifestyle',
  ];

  bool _isResolvingUrl = false;
  String? _resolvingSourceId;
  bool _urlFromPreset = false;
  RssFeedSource? _activePresetSource;
  RssResolvedArticle? _previewArticle;
  String? _autoResolvedBannerMessage;

  bool _isLoading = false;
  String _loadingStep = '';
  Timer? _loadingStageTimer;
  Article? _translatedArticle;
  List<Article> _historyArticles = [];

  bool get _isTestBinding =>
      WidgetsBinding.instance.runtimeType.toString().contains('TestWidgetsFlutterBinding');

  @override
  void initState() {
    super.initState();
    _loadHistory();
    _loadSavedGeminiKey();
  }

  @override
  void dispose() {
    _loadingStageTimer?.cancel();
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
        const SnackBar(
          content: Text('Đã xóa bài báo khỏi lịch sử'),
          duration: Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.ink,
        ),
      );
    }
  }

  Future<void> _pasteFromClipboard() async {
    HapticFeedback.lightImpact();
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data != null && data.text != null && data.text!.trim().isNotEmpty) {
      setState(() {
        _urlController.text = data.text!.trim();
        _urlFromPreset = false;
        _activePresetSource = null;
        _previewArticle = null;
        _autoResolvedBannerMessage = null;
      });
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bộ nhớ tạm hiện đang trống.'),
          duration: Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.ink,
        ),
      );
    }
  }

  Future<void> _onTapQuickTrySource(RssFeedSource source) async {
    if (_isResolvingUrl || _isLoading) return;
    HapticFeedback.selectionClick();

    final String previousUrl = _previewArticle?.link ?? _urlController.text.trim();

    setState(() {
      _selectedCategory = source.category;
      _activePresetSource = source;
      _isResolvingUrl = true;
      _resolvingSourceId = source.id;
      _autoResolvedBannerMessage = null;
    });

    try {
      final resolved = await RssArticleResolver.instance.pickArticleForSource(
        source,
        excludeUrl: previousUrl.isNotEmpty ? previousUrl : null,
      );
      if (!mounted) return;
      setState(() {
        _urlController.text = resolved.link;
        _selectedCategory = source.category;
        _activePresetSource = source;
        _previewArticle = resolved;
        _urlFromPreset = true;
        _isResolvingUrl = false;
        _resolvingSourceId = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isResolvingUrl = false;
        _resolvingSourceId = null;
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'.replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _onTapCategoryChip(String cat) async {
    if (_isLoading) return;
    HapticFeedback.selectionClick();

    final String currentText = _urlController.text.trim();
    final bool shouldAutoSuggest = currentText.isEmpty ||
        (_urlFromPreset && _previewArticle != null && currentText == _previewArticle!.link);

    setState(() {
      _selectedCategory = cat;
      _autoResolvedBannerMessage = null;
    });

    if (shouldAutoSuggest) {
      await _pickRandomArticleForCategory(cat);
    }
  }

  Future<void> _pickRandomArticleForCategory(String category) async {
    if (_isResolvingUrl || _isLoading) return;
    final matchingSource = RssArticleResolver.sourceForCategory(category);
    final String previousUrl = _previewArticle?.link ?? _urlController.text.trim();

    setState(() {
      _isResolvingUrl = true;
      _resolvingSourceId = matchingSource.id;
      _autoResolvedBannerMessage = null;
    });

    try {
      final resolved = await RssArticleResolver.instance.pickArticleForCategory(
        category,
        excludeUrl: previousUrl.isNotEmpty ? previousUrl : null,
      );
      if (!mounted) return;
      setState(() {
        _urlController.text = resolved.link;
        _selectedCategory = resolved.category;
        _activePresetSource = matchingSource;
        _previewArticle = resolved;
        _urlFromPreset = true;
        _isResolvingUrl = false;
        _resolvingSourceId = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isResolvingUrl = false;
        _resolvingSourceId = null;
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$e'.replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _shufflePreviewArticle() async {
    if (_isResolvingUrl || _isLoading) return;
    HapticFeedback.lightImpact();

    final source = _activePresetSource ??
        RssArticleResolver.sourceForCategory(_selectedCategory);
    await _onTapQuickTrySource(source);
  }

  void _onUrlChanged(String value) {
    final trimmed = value.trim();
    setState(() {
      _autoResolvedBannerMessage = null;
      if (_previewArticle == null || trimmed != _previewArticle!.link) {
        _urlFromPreset = false;
        _activePresetSource = null;
        _previewArticle = null;
      }
    });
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
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoading = true;
      _loadingStep = 'Đang kiểm tra & cào nội dung bài báo...';
      _translatedArticle = null;
      _autoResolvedBannerMessage = null;
    });

    try {
      _loadingStageTimer?.cancel();
      _loadingStageTimer = Timer(const Duration(milliseconds: 1400), () {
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
        onAutoResolvedFromIndex: (resolvedUrl, resolvedTitle) {
          if (!mounted) return;
          final matchedSource = RssArticleResolver.findMatchingSourceForUrl(
            resolvedUrl,
            fallbackCategory: _selectedCategory,
          );
          setState(() {
            _urlController.text = resolvedUrl;
            _urlFromPreset = true;
            _activePresetSource = matchedSource;
            _autoResolvedBannerMessage =
                'Đã tự động chọn bài báo mới nhất từ chuyên mục này';
            if (resolvedTitle != null && resolvedTitle.isNotEmpty) {
              _previewArticle = RssResolvedArticle(
                title: resolvedTitle,
                link: resolvedUrl,
                pubDate: '',
                sourceName: matchedSource?.sourceName ??
                    (Uri.tryParse(resolvedUrl)?.host.replaceFirst('www.', '') ?? 'Tin tức'),
                category: _selectedCategory,
                rssUrl: matchedSource?.rssUrl ?? '',
              );
            }
          });
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Đã tự động chọn bài báo mới nhất từ chuyên mục này'),
              backgroundColor: AppColors.accent,
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 3),
            ),
          );
        },
      );

      if (mounted) {
        _loadingStageTimer?.cancel();
        setState(() {
          _translatedArticle = article;
          _isLoading = false;
        });
        await _loadHistory();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎉 AI đã dịch xong và lưu bài báo thành công!'),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      _loadingStageTimer?.cancel();
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        final cleanError = '$e'.replaceFirst('Exception: ', '');
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: AppColors.paper,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.featureCard,
              side: const BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
            ),
            title: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: AppColors.error),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Lỗi Dịch Bài Báo',
                    style: AppTypography.cardHeadline.copyWith(fontSize: 18),
                  ),
                ),
              ],
            ),
            content: Text(
              '$cleanError\n\n💡 Gợi ý:\n• Kiểm tra xem điện thoại của bạn đã bật Wi-Fi hoặc 4G/5G chưa.\n• Chạm các nút gợi ý báo uy tín để lấy link bài báo chi tiết mới nhất tự động.\n• Nếu muốn đồng bộ với MySQL trên máy tính, chạm biểu tượng Wi-Fi góc trên để nhập IP máy tính.',
              style: AppTypography.bodyUi.copyWith(fontSize: 14, height: 1.45),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'Đã hiểu',
                  style: AppTypography.labelStrong.copyWith(color: AppColors.accent),
                ),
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
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.featureCard,
          side: const BorderSide(color: AppColors.hairline, width: AppElevation.hairlineWidth),
        ),
        title: Row(
          children: [
            const Icon(Icons.wifi_rounded, color: AppColors.accent),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                'Kết nối Máy tính (Tùy chọn)',
                style: AppTypography.cardHeadline.copyWith(fontSize: 16.5),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ứng dụng đã hỗ trợ chế độ Độc lập (Standalone) - tự động cào bài và dịch trực tiếp trên điện thoại không cần máy tính.',
              style: AppTypography.metaLabel.copyWith(fontSize: 13, height: 1.45),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Nếu bạn muốn kết nối với MySQL backend trên máy tính (cùng mạng Wi-Fi), hãy nhập địa chỉ IP của máy tính:',
              style: AppTypography.labelStrong.copyWith(fontSize: 13),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: ipController,
              decoration: InputDecoration(
                hintText: 'Ví dụ: 172.16.0.88',
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                  borderRadius: AppRadius.panel,
                  borderSide: const BorderSide(color: AppColors.hairline),
                ),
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
            child: Text(
              'Mặc định',
              style: AppTypography.labelStrong.copyWith(color: AppColors.muted),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: Colors.white,
              elevation: AppElevation.none,
              shape: RoundedRectangleBorder(borderRadius: AppRadius.control),
            ),
            onPressed: () async {
              final newIp = ipController.text.trim();
              Navigator.pop(ctx);
              await ArticleService.instance.setCustomBackendIp(newIp);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Đã cập nhật IP máy tính thành công!'),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: AppColors.ink,
                ),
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
      category: _translatedArticle?.category,
    );

    if (!mounted) return;
    final enriched = def.copyWith(
      contextSentence: sentence.trim().isNotEmpty ? sentence.trim() : def.contextSentence,
      sourceArticleTitle: _translatedArticle?.titleEn,
      sourceArticleId: _translatedArticle?.id,
    );
    WordLookupBottomSheet.show(context, enriched);
  }

  Widget _buildEditorialPreviewStrip() {
    if (!_isResolvingUrl && _previewArticle == null && _autoResolvedBannerMessage == null) {
      return const SizedBox.shrink();
    }

    return AnimatedSize(
      duration: AppMotion.fast,
      curve: AppMotion.enter,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.xs),
        child: _isResolvingUrl
            ? Container(
                key: const ValueKey('preview_resolving_strip'),
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: AppElevation.tonalPanel(
                  color: AppColors.paperAlt,
                  borderColor: AppColors.hairline,
                  borderRadius: AppRadius.panel,
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.accent,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Đang chọn bài báo mới nhất từ RSS...',
                        style: AppTypography.metaLabel.copyWith(
                          fontSize: 12.5,
                          color: AppColors.accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : Container(
                key: const ValueKey('resolved_preview_strip'),
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: AppElevation.tonalPanel(
                  color: AppColors.accentSoft.withValues(alpha: 0.55),
                  borderColor: AppColors.accentBorder,
                  borderRadius: AppRadius.panel,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_autoResolvedBannerMessage != null) ...[
                      Row(
                        children: [
                          const Icon(
                            Icons.auto_fix_high_rounded,
                            size: 14,
                            color: AppColors.accent,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _autoResolvedBannerMessage!,
                              style: AppTypography.metaLabel.copyWith(
                                fontSize: 11.5,
                                color: AppColors.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_previewArticle != null) const SizedBox(height: 6),
                    ],
                    if (_previewArticle != null)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.surface,
                                        borderRadius: AppRadius.control,
                                        border: Border.all(
                                          color: AppColors.accentBorder,
                                          width: AppElevation.hairlineWidth,
                                        ),
                                      ),
                                      child: Text(
                                        _previewArticle!.sourceName.toUpperCase(),
                                        style: AppTypography.metaLabel.copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.4,
                                          color: AppColors.accent,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _previewArticle!.category,
                                      style: AppTypography.metaLabel.copyWith(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.forCategory(_previewArticle!.category),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _previewArticle!.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.cardHeadline.copyWith(
                                    fontSize: 13.5,
                                    height: 1.32,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Material(
                            color: AppColors.surface,
                            borderRadius: AppRadius.control,
                            child: InkWell(
                              key: const ValueKey('shuffle_article_button'),
                              onTap: _shufflePreviewArticle,
                              borderRadius: AppRadius.control,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: AppRadius.control,
                                  border: Border.all(
                                    color: AppColors.accentBorder,
                                    width: AppElevation.hairlineWidth,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.shuffle_rounded,
                                      size: 14,
                                      color: AppColors.accent,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Đổi bài khác',
                                      style: AppTypography.labelStrong.copyWith(
                                        fontSize: 11.5,
                                        color: AppColors.accent,
                                      ),
                                    ),
                                  ],
                                ),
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

  Widget _buildHeroUrlCard() {
    return Container(
      padding: AppSpacing.cardPadding,
      decoration: AppElevation.editorialCard(
        color: AppColors.surface,
        borderColor: AppColors.hairlineStrong,
        borderRadius: AppRadius.featureCard,
        withSubtleLift: true,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header + Prominent One-Tap Quick Paste Action
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  borderRadius: AppRadius.control,
                ),
                child: const Icon(
                  Icons.link_rounded,
                  size: 18,
                  color: AppColors.accent,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'URL BÀI BÁO TIẾNG VIỆT',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelStrong.copyWith(
                    fontSize: 11.5,
                    color: AppColors.accent,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Material(
                color: AppColors.accentSoft,
                borderRadius: AppRadius.fullPill,
                child: InkWell(
                  key: const ValueKey('quick_paste_url_button'),
                  onTap: _pasteFromClipboard,
                  borderRadius: AppRadius.fullPill,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.fullPill,
                      border: Border.all(
                        color: AppColors.accentBorder,
                        width: AppElevation.hairlineWidth,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.content_paste_rounded,
                          size: 15,
                          color: AppColors.accent,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          'Dán URL',
                          style: AppTypography.labelStrong.copyWith(
                            fontSize: 12,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),

          // URL Input
          TextField(
            controller: _urlController,
            onChanged: _onUrlChanged,
            style: AppTypography.bodyUi.copyWith(color: AppColors.ink),
            decoration: InputDecoration(
              hintText: 'https://vnexpress.net/... hoặc chạm nguồn bên dưới',
              hintStyle: AppTypography.bodyUi.copyWith(
                fontSize: 13.5,
                color: AppColors.mutedLight,
              ),
              filled: true,
              fillColor: AppColors.paperAlt,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppRadius.panel,
                borderSide: const BorderSide(
                  color: AppColors.hairline,
                  width: AppElevation.hairlineWidth,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: AppRadius.panel,
                borderSide: const BorderSide(
                  color: AppColors.accent,
                  width: 1.4,
                ),
              ),
              suffixIcon: _urlController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.muted),
                      onPressed: () {
                        _urlController.clear();
                        _onUrlChanged('');
                      },
                    )
                  : null,
            ),
          ),

          // Compact Editorial Preview Strip (Resolved Title, Source & Shuffle button)
          _buildEditorialPreviewStrip(),

          const SizedBox(height: AppSpacing.sm),

          // Quick-Try RSS Sources
          Row(
            children: [
              const Icon(Icons.flash_on_rounded, size: 14, color: AppColors.warning),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Thử nhanh bài mới từ các báo uy tín:',
                  style: AppTypography.metaLabel.copyWith(fontSize: 11.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: RssArticleResolver.quickTrySources.map((source) {
                final bool isChipLoading =
                    _isResolvingUrl && _resolvingSourceId == source.id;
                final bool isChipActive =
                    _activePresetSource?.id == source.id && _urlFromPreset;
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Material(
                    color: isChipActive ? AppColors.accentSoft : AppColors.paperAlt,
                    borderRadius: AppRadius.fullPill,
                    child: InkWell(
                      key: ValueKey('quick_try_${source.id}'),
                      onTap: () => _onTapQuickTrySource(source),
                      borderRadius: AppRadius.fullPill,
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.fullPill,
                          border: Border.all(
                            color: isChipActive ? AppColors.accent : AppColors.hairline,
                            width: AppElevation.hairlineWidth,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (isChipLoading) ...[
                              const SizedBox(
                                width: 11,
                                height: 11,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: AppColors.accent,
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            Text(
                              source.label,
                              style: AppTypography.metaLabel.copyWith(
                                fontSize: 11.5,
                                color: isChipActive ? AppColors.accentHover : AppColors.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: AppSpacing.md),

          // Category Header + Adjacent "Gợi ý bài" Dice Button
          Row(
            children: [
              Expanded(
                child: Text(
                  'Chuyên mục bài báo:',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.labelStrong.copyWith(
                    fontSize: 13,
                    color: AppColors.inkSecondary,
                  ),
                ),
              ),
              Material(
                color: AppColors.paperAlt,
                borderRadius: AppRadius.fullPill,
                child: InkWell(
                  key: const ValueKey('suggest_category_article_button'),
                  onTap: () => _pickRandomArticleForCategory(_selectedCategory),
                  borderRadius: AppRadius.fullPill,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.fullPill,
                      border: Border.all(
                        color: AppColors.hairline,
                        width: AppElevation.hairlineWidth,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.casino_outlined,
                          size: 14,
                          color: AppColors.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Gợi ý bài',
                          style: AppTypography.labelStrong.copyWith(
                            fontSize: 11.5,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _categories.map((cat) {
                final isSelected = _selectedCategory == cat;
                final catColor = AppColors.forCategory(cat);
                return Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.xs),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: AppRadius.fullPill,
                    child: InkWell(
                      key: ValueKey('category_chip_$cat'),
                      onTap: () => _onTapCategoryChip(cat),
                      borderRadius: AppRadius.fullPill,
                      child: AnimatedContainer(
                        duration: AppMotion.fast,
                        curve: AppMotion.tactile,
                        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                        decoration: BoxDecoration(
                          color: isSelected ? catColor : AppColors.paperAlt,
                          borderRadius: AppRadius.fullPill,
                          border: Border.all(
                            color: isSelected ? catColor : AppColors.hairline,
                            width: AppElevation.hairlineWidth,
                          ),
                        ),
                        child: Text(
                          cat,
                          style: AppTypography.labelStrong.copyWith(
                            fontSize: 12.5,
                            color: isSelected ? Colors.white : AppColors.inkSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: AppSpacing.sm),

          // Collapsible Gemini API key
          InkWell(
            onTap: () => setState(() => _showGeminiKeyField = !_showGeminiKeyField),
            borderRadius: AppRadius.control,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    _showGeminiKeyField ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                    size: 18,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Cài đặt Gemini API Key (Tùy chọn nâng cao)',
                      style: AppTypography.metaLabel.copyWith(fontSize: 12),
                    ),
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
              style: AppTypography.bodyUi.copyWith(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Nhập AIzaSy... (Nếu để trống sẽ dùng AI miễn phí mặc định)',
                hintStyle: AppTypography.metaLabel.copyWith(
                  fontSize: 12,
                  color: AppColors.mutedLight,
                ),
                filled: true,
                fillColor: AppColors.paperAlt,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadius.panel,
                  borderSide: const BorderSide(color: AppColors.hairline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadius.panel,
                  borderSide: const BorderSide(color: AppColors.accent),
                ),
              ),
            ),
          ],

          const SizedBox(height: AppSpacing.md),

          // Focused Primary Translate CTA
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _startTranslation,
              icon: _isLoading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.auto_awesome_rounded, size: 19),
              label: Text(
                _isLoading ? _loadingStep : 'TẠO BÀI BÁO TIẾNG ANH',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.accent.withValues(alpha: 0.72),
                disabledForegroundColor: Colors.white,
                elevation: AppElevation.none,
                shape: RoundedRectangleBorder(borderRadius: AppRadius.panel),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTranslatedOutputCard(Article article) {
    final catColor = AppColors.forCategory(article.category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  const Icon(Icons.check_circle_rounded, color: AppColors.success, size: 19),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      'BÀI BÁO TIẾNG ANH VỪA TẠO',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.labelStrong.copyWith(
                        fontSize: 12,
                        color: AppColors.success,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ArticleReaderScreen(article: article),
                  ),
                );
              },
              icon: const Icon(Icons.fullscreen_rounded, size: 16),
              label: const Text('Toàn màn hình', style: TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.accent,
                side: const BorderSide(color: AppColors.accentBorder),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: AppRadius.control),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),

        Container(
          padding: const EdgeInsets.all(18),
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
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: 0.12),
                      borderRadius: AppRadius.control,
                    ),
                    child: Text(
                      article.category.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: catColor,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Text(
                    article.formattedDate,
                    style: AppTypography.metaLabel.copyWith(fontSize: 12),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                article.titleEn,
                style: AppTypography.readerHeadline.copyWith(fontSize: 20),
              ),
              if (article.titleVi.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  article.titleVi,
                  style: AppTypography.subtitleTranslated.copyWith(fontSize: 13.5),
                ),
              ],
              const SizedBox(height: AppSpacing.sm),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: AppElevation.tonalPanel(
                  color: AppColors.accentSoft,
                  borderColor: AppColors.accentBorder,
                  borderRadius: AppRadius.panel,
                ),
                child: Row(
                  children: [
                    const Icon(Icons.touch_app_rounded, size: 16, color: AppColors.accent),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Chạm bất kỳ từ nào để tra nghĩa · Xanh: từ mới · Vàng: đang ôn.',
                        style: AppTypography.metaLabel.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accentHover,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              InteractiveArticleText(
                content: article.contentEn,
                highlightWords: article.highlightWords,
                fontSize: 16.5,
                onWordTap: _onWordTapped,
              ),

              const SizedBox(height: AppSpacing.lg),
              EndOfArticlePracticeCard(article: article),
              const SizedBox(height: AppSpacing.md),
              const Divider(height: 1, color: AppColors.hairline),
              const SizedBox(height: AppSpacing.sm),

              Row(
                children: [
                  const Icon(
                    Icons.bookmark_added_rounded,
                    size: 18,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Đã lưu vào Trang chủ & Máy',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.metaLabel.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.success,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ArticleReaderScreen(article: article),
                        ),
                      );
                    },
                    icon: const Icon(Icons.chrome_reader_mode_rounded, size: 16),
                    label: const Text('Đọc chuyên sâu', style: TextStyle(fontSize: 13)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: Colors.white,
                      elevation: AppElevation.none,
                      shape: RoundedRectangleBorder(borderRadius: AppRadius.panel),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.paper,
      appBar: AppBar(
        backgroundColor: AppColors.paper,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.none,
        scrolledUnderElevation: AppElevation.none,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: AppColors.accentSoft,
                borderRadius: AppRadius.panel,
                border: Border.all(
                  color: AppColors.accentBorder,
                  width: AppElevation.hairlineWidth,
                ),
              ),
              child: const Icon(
                Icons.auto_awesome,
                color: AppColors.accent,
                size: 20,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dịch Báo URL Bằng AI',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.cardHeadline.copyWith(fontSize: 18),
                  ),
                  Text(
                    'Nhập link báo tiếng Việt để tạo bài báo tiếng Anh',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.metaLabel.copyWith(fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.wifi_rounded, color: AppColors.accent),
            tooltip: 'Kết nối máy tính (Tùy chọn)',
            onPressed: _showServerConfigDialog,
          ),
          const SizedBox(width: AppSpacing.xxs),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.hairline),
        ),
      ),
      body: SingleChildScrollView(
        padding: AppSpacing.pageAll,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeroUrlCard(),

            if (_isLoading) ...[
              const SizedBox(height: AppSpacing.lg),
              _TranslationLoadingShimmer(
                stepLabel: _loadingStep,
                isTestBinding: _isTestBinding,
              ),
            ],

            if (_translatedArticle != null)
              _buildTranslatedOutputCard(_translatedArticle!),

            // 3. LỊCH SỬ BÀI BÁO ĐÃ DỊCH TỪ URL
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                const Icon(Icons.history_rounded, size: 19, color: AppColors.muted),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'LỊCH SỬ BÀI BÁO ĐÃ DỊCH',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.labelStrong.copyWith(
                      fontSize: 12,
                      color: AppColors.muted,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  '${_historyArticles.length} bài',
                  style: AppTypography.tabularNumeric.copyWith(
                    fontSize: 12,
                    color: AppColors.muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            if (_historyArticles.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.lg,
                ),
                decoration: AppElevation.editorialCard(
                  color: AppColors.surfaceSubtle,
                  borderColor: AppColors.hairline,
                  borderRadius: AppRadius.card,
                ),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.paperAlt,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.hairline,
                          width: AppElevation.hairlineWidth,
                        ),
                      ),
                      child: const Icon(
                        Icons.link_off_rounded,
                        size: 24,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Chưa có bài báo nào được dịch từ URL.',
                      textAlign: TextAlign.center,
                      style: AppTypography.labelStrong.copyWith(
                        fontSize: 14,
                        color: AppColors.inkSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Chạm một nguồn báo phía trên hoặc dán đường dẫn để tạo bài đọc song ngữ đầu tiên.',
                      textAlign: TextAlign.center,
                      style: AppTypography.metaLabel.copyWith(fontSize: 12.5),
                    ),
                  ],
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
                    margin: const EdgeInsets.only(bottom: AppSpacing.xs),
                    decoration: AppElevation.editorialCard(borderRadius: AppRadius.panel),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      title: Text(
                        art.titleEn,
                        style: AppTypography.cardHeadline.copyWith(fontSize: 15),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          '${art.formattedDate} • ${art.category}${art.titleVi.isNotEmpty ? ' • ${art.titleVi}' : ''}',
                          style: AppTypography.metaLabel.copyWith(fontSize: 12),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: AppColors.error,
                            ),
                            onPressed: () => _deleteArticle(art.id),
                            tooltip: 'Xóa bài báo',
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: AppColors.muted,
                          ),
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

            const SizedBox(height: AppSpacing.xl),
          ],
        ),
      ),
    );
  }
}

class _TranslationLoadingShimmer extends StatefulWidget {
  final String stepLabel;
  final bool isTestBinding;

  const _TranslationLoadingShimmer({
    required this.stepLabel,
    required this.isTestBinding,
  });

  @override
  State<_TranslationLoadingShimmer> createState() =>
      _TranslationLoadingShimmerState();
}

class _TranslationLoadingShimmerState extends State<_TranslationLoadingShimmer>
    with SingleTickerProviderStateMixin {
  static const List<String> _rotatingStatusMessages = [
    'Scoop đang lướt qua bài báo...',
    'Đang dịch sang tiếng Anh tự nhiên...',
    'Đang dùng bút xanh đánh dấu từ vựng hay cho bạn...',
  ];

  late final AnimationController _controller;
  Timer? _messageTimer;
  int _messageIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (!widget.isTestBinding) {
      _controller.repeat();
      _messageTimer = Timer.periodic(const Duration(milliseconds: 2500), (_) {
        if (!mounted) return;
        setState(() {
          _messageIndex = (_messageIndex + 1) % _rotatingStatusMessages.length;
        });
      });
    }
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeCopy = _rotatingStatusMessages[_messageIndex];

    return Container(
      key: const ValueKey('url_translation_loading_card'),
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
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 82,
                height: 82,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.accentSoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.accentBorder,
                    width: AppElevation.hairlineWidth,
                  ),
                ),
                child: const MascotWidget(
                  key: ValueKey('url_loading_scoop_mascot'),
                  pose: ScoopPose.idle,
                  mode: MascotMotionMode.float,
                  size: 76,
                  floatAmplitude: 4.5,
                  semanticLabel: 'Scoop đang chuẩn bị bài báo song ngữ',
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (!widget.isTestBinding)
                          const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.accent,
                            ),
                          )
                        else
                          const Icon(
                            Icons.auto_awesome_rounded,
                            size: 14,
                            color: AppColors.accent,
                          ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            widget.stepLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.metaLabel.copyWith(
                              fontSize: 11.5,
                              color: AppColors.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    AnimatedSwitcher(
                      duration: AppMotion.normal,
                      switchInCurve: AppMotion.enter,
                      switchOutCurve: AppMotion.exit,
                      child: Text(
                        activeCopy,
                        key: ValueKey<String>(activeCopy),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.cardHeadline.copyWith(
                          fontSize: 15,
                          height: 1.32,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          const Divider(height: 1, color: AppColors.hairline),
          const SizedBox(height: AppSpacing.md),
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final double pulse = 0.55 +
                  0.45 *
                      (0.5 +
                          0.5 *
                              ((_controller.value * 2 - 1).abs() * -1 + 1));
              final Color barColor =
                  AppColors.paperAlt.withValues(alpha: pulse.clamp(0.4, 1.0));

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _ShimmerBar(widthFactor: 0.92, height: 18, color: barColor),
                  const SizedBox(height: 8),
                  _ShimmerBar(widthFactor: 0.68, height: 14, color: barColor),
                  const SizedBox(height: AppSpacing.md),
                  _ShimmerBar(widthFactor: 1.0, height: 12, color: barColor),
                  const SizedBox(height: 8),
                  _ShimmerBar(widthFactor: 0.96, height: 12, color: barColor),
                  const SizedBox(height: 8),
                  _ShimmerBar(widthFactor: 0.84, height: 12, color: barColor),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ShimmerBar extends StatelessWidget {
  final double widthFactor;
  final double height;
  final Color color;

  const _ShimmerBar({
    required this.widthFactor,
    required this.height,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: color,
          borderRadius: AppRadius.control,
        ),
      ),
    );
  }
}
