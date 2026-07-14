import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'constants.dart';
import 'logger.dart';
import 'music_model.dart';
import 'player_page.dart';
import 'python_bridge.dart';
import 'settings_page.dart';

class MusicListPage extends StatefulWidget {
  const MusicListPage({super.key});

  @override
  State<MusicListPage> createState() => _MusicListPageState();
}

class _MusicListPageState extends State<MusicListPage>
    with WidgetsBindingObserver {
  static const _prefsKey = AppConstants.prefsKeySources;
  static const _prefsKeySize = AppConstants.prefsKeySize;
  static const _prefsKeyQuality = AppConstants.prefsKeyQuality;
  static const _prefsKeyHistory = AppConstants.prefsKeyHistory;

  final _controller = TextEditingController();
  final _searchFocusNode = FocusNode();
  List<SongInfo> _songs = [];
  bool _isSearching = false;
  bool _isDownloading = false;
  String? _errorMessage;
  List<String> _searchHistory = [];
  bool _isSearchFocused = false;

  final Set<int> _selectedIds = {};
  bool _isMultiSelectMode = false;
  final Set<String> _selectedSources = {};
  int _searchSize = AppConstants.defaultSearchSize;
  String _audioQuality = AppConstants.defaultQuality;
  bool _prefsLoaded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchFocusNode.addListener(() {
      if (_searchFocusNode.hasFocus != _isSearchFocused) {
        setState(() => _isSearchFocused = _searchFocusNode.hasFocus);
      }
    });
    _loadPrefs();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _hideKeyboard();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final savedSources = prefs.getStringList(_prefsKey);
    final savedSize = prefs.getInt(_prefsKeySize);
    final savedHistory = prefs.getStringList(_prefsKeyHistory) ?? <String>[];
    if (mounted) {
      setState(() {
        _selectedSources.clear();
        if (savedSources != null && savedSources.isNotEmpty) {
          _selectedSources.addAll(
            savedSources.where((s) => AppConstants.allSources.contains(s)),
          );
        }
        if (_selectedSources.isEmpty)
          _selectedSources.add(AppConstants.sourceQQ);
        if (savedSize != null && savedSize >= 5 && savedSize <= 50)
          _searchSize = savedSize;
        final savedQuality = prefs.getString(_prefsKeyQuality);
        if (savedQuality != null && savedQuality.isNotEmpty)
          _audioQuality = savedQuality;
        _searchHistory = savedHistory;
        _prefsLoaded = true;
      });
    }
  }

  Future<void> _saveHistory() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKeyHistory, _searchHistory);
  }

  void _addToHistory(String keyword) {
    _searchHistory.remove(keyword);
    _searchHistory.insert(0, keyword);
    if (_searchHistory.length > AppConstants.maxHistoryCount) {
      _searchHistory = _searchHistory.sublist(0, AppConstants.maxHistoryCount);
    }
    _saveHistory();
  }

  void _removeHistoryItem(String keyword) {
    _searchHistory.remove(keyword);
    _saveHistory();
    setState(() {});
  }

  void _clearHistory() {
    _searchHistory.clear();
    _saveHistory();
    setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchFocusNode.dispose();
    _controller.dispose();
    super.dispose();
  }

  // ======================== Build ========================

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isMultiSelectMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isMultiSelectMode) {
          setState(() {
            _isMultiSelectMode = false;
            _selectedIds.clear();
          });
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text(AppConstants.appTitle),
          backgroundColor: AppConstants.colorWhite,
          surfaceTintColor: AppConstants.colorWhite,
          elevation: 0,
          actions: [
            IconButton(
              icon: const Icon(Icons.settings_outlined),
              onPressed: _openSettings,
              tooltip: AppConstants.labelSettings,
            ),
          ],
        ),
        body: Column(
          children: [
            const SizedBox(height: AppConstants.spacingM),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConstants.paddingHorizontal,
              ),
              child: _buildSearchField(),
            ),
            const SizedBox(height: AppConstants.spacingM),
            Expanded(child: _buildBody()),
            if (_isMultiSelectMode) _buildBottomBar(),
          ],
        ),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsPage(
          selectedSources: _selectedSources,
          searchSize: _searchSize,
          audioQuality: _audioQuality,
        ),
      ),
    );
    _hideKeyboard();
    await _loadPrefs();
  }

  // ======================== 搜索框 ========================

  Widget _buildSearchField() {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _searchFocusNode,
                cursorColor: AppConstants.colorBlue,
                textInputAction: TextInputAction.search,
                onSubmitted: (value) => _handleSubmit(value.trim()),
                decoration: InputDecoration(
                  hintText: AppConstants.hintSearch,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(
                      AppConstants.radiusChip,
                    ),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: AppConstants.colorGrey100,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.paddingHorizontal,
                    vertical: AppConstants.spacingS,
                  ),
                  suffixIcon: _controller.text.isNotEmpty || _isSearching
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear,
                            size: AppConstants.iconSizeMedium,
                          ),
                          onPressed: _clearSearch,
                        )
                      : null,
                ),
                style: const TextStyle(fontSize: 15),
              ),
            ),
            const SizedBox(width: AppConstants.spacingS),
            ElevatedButton(
              onPressed: _isSearching
                  ? null
                  : () => _handleSubmit(_controller.text.trim()),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.colorBlue,
                foregroundColor: AppConstants.colorWhite,
                disabledBackgroundColor: AppConstants.colorBlue200,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.radiusChip),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: AppConstants.spacingS,
                ),
                textStyle: const TextStyle(fontSize: 13),
              ),
              child: Text(
                _isSearching
                    ? AppConstants.searchingText
                    : AppConstants.searchNowText,
              ),
            ),
          ],
        ),
        if (_isSearchFocused && _searchHistory.isNotEmpty)
          _buildSearchHistory(),
      ],
    );
  }

  Widget _buildSearchHistory() {
    return Container(
      margin: const EdgeInsets.only(top: AppConstants.spacingXS),
      decoration: BoxDecoration(
        color: AppConstants.colorWhite,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ..._searchHistory.map((kw) => _buildHistoryItem(kw)),
          const Divider(height: 0.5, thickness: 0.5),
          SizedBox(
            height: 36,
            child: TextButton(
              onPressed: _clearHistory,
              style: TextButton.styleFrom(
                foregroundColor: Colors.grey,
                textStyle: const TextStyle(fontSize: 12),
                padding: EdgeInsets.zero,
              ),
              child: const Text(AppConstants.labelClearHistory),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryItem(String keyword) {
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          const SizedBox(width: AppConstants.spacingXL),
          Icon(
            Icons.history,
            size: AppConstants.iconSizeSmall,
            color: AppConstants.colorGrey400,
          ),
          const SizedBox(width: AppConstants.spacingM),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _controller.text = keyword;
                _controller.selection = TextSelection.fromPosition(
                  TextPosition(offset: keyword.length),
                );
                _handleSubmit(keyword);
              },
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  keyword,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppConstants.colorBlack87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.close,
              size: AppConstants.iconSizeSmall,
              color: AppConstants.colorGrey400,
            ),
            onPressed: () => _removeHistoryItem(keyword),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          const SizedBox(width: AppConstants.spacingXS),
        ],
      ),
    );
  }

  void _handleSubmit(String text) {
    if (text.isEmpty) return;
    _search(text);
  }

  // ======================== Loading 弹框 ========================

  void _showLoadingDialog(String message) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: Center(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 48),
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 32),
            decoration: BoxDecoration(
              color: AppConstants.colorWhite,
              borderRadius: BorderRadius.circular(AppConstants.radiusCard),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: AppConstants.loadingIndicatorSize,
                  height: AppConstants.loadingIndicatorSize,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                const SizedBox(height: AppConstants.iconSizeMedium),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 15,
                    color: AppConstants.colorBlack87,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _dismissLoadingDialog() {
    if (mounted) Navigator.of(context, rootNavigator: true).pop();
  }

  // ======================== 搜索 ========================

  Future<void> _search(String keyword) async {
    _hideKeyboard();
    _addToHistory(keyword);
    _showLoadingDialog(AppConstants.searchingDialog);
    await Future.delayed(AppConstants.durationDelay);
    setState(() {
      _isSearching = true;
      _errorMessage = null;
      _selectedIds.clear();
      _isMultiSelectMode = false;
    });

    try {
      final response = await PythonBridge.search(
        keyword,
        sources: _selectedSources.toList(),
        searchSize: _searchSize,
        quality: _audioQuality,
      );
      final allSongs = <SongInfo>[];
      for (final entry in response.entries) {
        allSongs.addAll(entry.value);
      }
      setState(() {
        _songs = allSongs;
        _isSearching = false;
      });
      _dismissLoadingDialog();
      _hideKeyboard();
    } on PythonBridgeException catch (e) {
      AppLogger.error(AppConstants.logSearchFailed, e);
      _dismissLoadingDialog();
      _hideKeyboard();
      setState(() {
        _isSearching = false;
        _errorMessage = _extractBrief(e.message);
      });
    } catch (e) {
      AppLogger.error(AppConstants.logSearchError, e);
      _hideKeyboard();
      setState(() {
        _isSearching = false;
        _errorMessage = e.toString();
      });
    }
  }

  void _hideKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    FocusScope.of(context).unfocus();
  }

  void _clearSearch() {
    _controller.clear();
    setState(() {
      _songs = [];
      _errorMessage = null;
      _selectedIds.clear();
      _isMultiSelectMode = false;
    });
  }

  String _extractBrief(String raw) {
    final lines = raw.split('\n');
    for (var i = lines.length - 1; i >= 0; i--) {
      final line = lines[i].trim();
      if (line.isNotEmpty && !line.startsWith('File ')) return line;
    }
    return raw.length > 120 ? '${raw.substring(0, 120)}...' : raw;
  }

  // ======================== 主体区域 ========================

  Widget _buildBody() {
    if (_errorMessage != null) return _buildErrorView();
    if (_songs.isEmpty && !_isSearching) return _buildEmptyView();
    if (_songs.isEmpty) return const SizedBox.shrink();
    return ListView.separated(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.paddingHorizontal,
        vertical: AppConstants.spacingM,
      ),
      itemCount: _songs.length,
      separatorBuilder: (_, __) => Divider(
        height: 0.5,
        thickness: 0.5,
        color: AppConstants.colorGrey300,
      ),
      itemBuilder: (context, index) => _buildSongTile(_songs[index], index),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.music_note, size: 64, color: AppConstants.colorGrey300),
          const SizedBox(height: AppConstants.spacingXL),
          Text(
            AppConstants.hintEmptySearch,
            style: TextStyle(fontSize: 15, color: AppConstants.colorGrey500),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: AppConstants.colorRed300,
            ),
            const SizedBox(height: AppConstants.spacingXL),
            const Text(
              AppConstants.searchFailed,
              style: TextStyle(fontSize: 15, color: AppConstants.colorRed),
            ),
            const SizedBox(height: AppConstants.spacingM),
            Text(
              _errorMessage ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppConstants.colorGrey500),
            ),
            const SizedBox(height: AppConstants.spacingXXL),
            TextButton.icon(
              onPressed: () => _handleSubmit(_controller.text.trim()),
              icon: const Icon(
                Icons.refresh,
                size: AppConstants.iconSizeNormal,
              ),
              label: const Text(AppConstants.labelRetry),
            ),
          ],
        ),
      ),
    );
  }

  // ======================== 歌曲条目 ========================

  Widget _buildSongTile(SongInfo song, int index) {
    final isSelected = _selectedIds.contains(index);

    void toggleSelect() {
      setState(() {
        if (isSelected) { _selectedIds.remove(index); } else { _selectedIds.add(index); }
      });
    }

    if (_isMultiSelectMode) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: toggleSelect,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Checkbox(
              value: isSelected,
              onChanged: (_) => toggleSelect(),
              side: BorderSide(color: isSelected ? AppConstants.colorBlue : AppConstants.colorGrey300, width: 1.5),
              fillColor: WidgetStateProperty.resolveWith<Color>((s) => s.contains(WidgetState.selected) ? AppConstants.colorBlue : AppConstants.colorTransparent),
              checkColor: AppConstants.colorWhite,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
            Expanded(child: _buildSongContent(song)),
          ],
        ),
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showSongMenu(song, index),
      onLongPress: () {
        setState(() {
          _isMultiSelectMode = true;
          _selectedIds.add(index);
        });
      },
      child: _buildSongContent(song),
    );
  }

  Widget _buildSongContent(SongInfo song) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppConstants.spacingM,
        horizontal: AppConstants.spacingXS,
      ),
      child: Row(
        children: [
          _buildCover(song),
          const SizedBox(width: AppConstants.spacingXL),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.displayTitle,
                  style: AppConstants.textSongTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: AppConstants.spacingXS),
                _buildMetaRow(song),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSongMenu(SongInfo song, int index) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_circle),
              title: const Text(AppConstants.labelPlay),
              subtitle: Text(song.displayTitle),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PlayerPage(
                      song: song,
                      playlist: _songs,
                      initialIndex: index,
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text(AppConstants.labelDownload),
              subtitle: Text(song.displayTitle),
              onTap: () {
                Navigator.pop(ctx);
                _downloadSong(song);
              },
            ),
            ListTile(
              leading: const Icon(Icons.checklist),
              title: const Text(AppConstants.labelMultiDownload),
              subtitle: const Text(AppConstants.labelMultiDownloadHint),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  _isMultiSelectMode = true;
                  _selectedIds.add(_songs.indexOf(song));
                });
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text('${AppConstants.singerLabel}${song.singers}'),
              subtitle: Text(
                '${AppConstants.albumLabel}${SongInfo.isValid(song.album) ? song.album! : AppConstants.labelUnknown}',
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(SongInfo song) {
    final coverUrl = song.coverUrl;
    return Container(
      width: AppConstants.coverSize,
      height: AppConstants.coverSize,
      decoration: BoxDecoration(
        color: AppConstants.colorGrey200,
        borderRadius: BorderRadius.circular(AppConstants.radiusCover),
      ),
      child:
          coverUrl != null && coverUrl.isNotEmpty && coverUrl.startsWith('http')
          ? ClipRRect(
              borderRadius: BorderRadius.circular(AppConstants.radiusCover),
              child: Image.network(
                coverUrl,
                width: AppConstants.coverSize,
                height: AppConstants.coverSize,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Icon(
                  Icons.music_note,
                  color: AppConstants.colorBlue400,
                  size: AppConstants.iconSizeLarge,
                ),
                loadingBuilder: (_, child, progress) {
                  if (progress == null) return child;
                  return Center(
                    child: SizedBox(
                      width: AppConstants.loadingIndicatorSmall,
                      height: AppConstants.loadingIndicatorSmall,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppConstants.colorBlue300,
                      ),
                    ),
                  );
                },
              ),
            )
          : Icon(
              Icons.music_note,
              color: AppConstants.colorBlue400,
              size: AppConstants.iconSizeLarge,
            ),
    );
  }

  Widget _buildMetaRow(SongInfo song) {
    final List<Widget> children = [];
    void _addItem(String? value, {bool isTag = false}) {
      if (!SongInfo.isValid(value)) return;
      if (children.isNotEmpty)
        children.add(Text(isTag ? ' ' : ' · ', style: AppConstants.textMeta));
      if (isTag) {
        children.add(
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.spacingXS,
              vertical: 1,
            ),
            decoration: BoxDecoration(
              color: AppConstants.colorBlue50,
              borderRadius: BorderRadius.circular(3),
            ),
            child: Text(
              value!,
              style: TextStyle(
                fontSize: 9,
                color: AppConstants.colorBlue700,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
      } else {
        children.add(Text(value!, style: AppConstants.textMeta));
      }
    }

    _addItem(song.album);
    _addItem(song.ext);
    _addItem(song.fileSize);
    _addItem(song.duration);
    _addItem(song.source, isTag: true);
    if (children.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 2, runSpacing: 2, children: children);
  }

  // ======================== 底部批量操作栏 ========================

  Widget _buildBottomBar() {
    final selectedCount = _selectedIds.length;
    final allSelected = selectedCount == _songs.length;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppConstants.paddingHorizontal,
        vertical: AppConstants.spacingM,
      ),
      decoration: BoxDecoration(
        color: AppConstants.colorWhite,
        border: Border(top: BorderSide(color: AppConstants.colorGrey200)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _isMultiSelectMode = false;
                  _selectedIds.clear();
                });
              },
              icon: const Icon(Icons.close, size: AppConstants.iconSizeNormal),
              label: const Text(AppConstants.labelCancel),
              style: TextButton.styleFrom(foregroundColor: Colors.grey),
            ),
            GestureDetector(
              onTap: () {
                setState(() {
                  if (allSelected) {
                    _selectedIds.clear();
                  } else {
                    for (var i = 0; i < _songs.length; i++) _selectedIds.add(i);
                  }
                });
              },
              child: Text(
                allSelected
                    ? AppConstants.labelDeselectAll
                    : AppConstants.labelSelectAll,
                style: TextStyle(
                  fontSize: 14,
                  color: AppConstants.colorBlue700,
                ),
              ),
            ),
            const Spacer(),
            Text(
              AppConstants.selectedCount(selectedCount),
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(width: AppConstants.spacingXL),
            ElevatedButton.icon(
              onPressed: selectedCount > 0 && !_isDownloading
                  ? () => _batchDownload()
                  : null,
              icon: _isDownloading
                  ? const SizedBox(
                      width: AppConstants.iconSizeSmall,
                      height: AppConstants.iconSizeSmall,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppConstants.colorWhite,
                      ),
                    )
                  : const Icon(
                      Icons.download,
                      size: AppConstants.iconSizeNormal,
                    ),
              label: Text(
                _isDownloading
                    ? AppConstants.downloadingText
                    : AppConstants.downloadSelected,
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppConstants.colorBlue,
                foregroundColor: AppConstants.colorWhite,
                disabledBackgroundColor: AppConstants.colorBlue200,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppConstants.radiusBtn),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppConstants.spacingXXL,
                  vertical: AppConstants.spacingM,
                ),
                textStyle: const TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ======================== 下载逻辑 ========================

  Future<void> _downloadSong(SongInfo song) async {
    _showLoadingDialog(AppConstants.downloadingDialog);
    await Future.delayed(AppConstants.durationDelay);
    try {
      final result = await PythonBridge.download(song, quality: _audioQuality);
      _dismissLoadingDialog();
      if (!mounted) return;
      _showSnackBar(
        result.isOk
            ? AppConstants.downloadComplete(result.savePath)
            : AppConstants.downloadFailed(result.error),
        result.isOk ? AppConstants.colorGreen : AppConstants.colorRed,
      );
    } catch (e) {
      AppLogger.error(AppConstants.logDownloadError, e);
      _dismissLoadingDialog();
      if (mounted)
        _showSnackBar(AppConstants.downloadException(e), AppConstants.colorRed);
    }
  }

  Future<void> _batchDownload() async {
    if (_selectedIds.isEmpty) return;
    final selectedSongs = _selectedIds.map((i) => _songs[i]).toList();
    _showLoadingDialog(AppConstants.downloadingCount(selectedSongs.length));
    await Future.delayed(AppConstants.durationDelay);
    setState(() => _isDownloading = true);
    try {
      final result = await PythonBridge.batchDownload(
        selectedSongs,
        quality: _audioQuality,
      );
      _dismissLoadingDialog();
      if (!mounted) return;
      setState(() => _isDownloading = false);
      final failed = result.results.where((r) => !r.isOk).toList();
      if (failed.isEmpty) {
        _showSnackBar(
          AppConstants.batchSuccess(result.okCount, result.totalCount),
          AppConstants.colorGreen,
        );
      } else {
        _showSnackBar(
          AppConstants.batchPartial(result.okCount, failed.length),
          AppConstants.colorOrange,
          long: true,
        );
      }
    } catch (e) {
      AppLogger.error(AppConstants.logBatchDownloadError, e);
      _dismissLoadingDialog();
      if (mounted) {
        setState(() => _isDownloading = false);
        _showSnackBar(AppConstants.batchException(e), AppConstants.colorRed);
      }
    }
  }

  void _showSnackBar(String message, Color color, {bool long = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        duration: long
            ? AppConstants.durationSnackBarLong
            : AppConstants.durationSnackBar,
      ),
    );
  }
}
