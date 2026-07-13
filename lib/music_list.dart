import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'logger.dart';
import 'music_model.dart';
import 'python_bridge.dart';
import 'settings_page.dart';

class MusicListPage extends StatefulWidget {
  const MusicListPage({super.key});

  @override
  State<MusicListPage> createState() => _MusicListPageState();
}

class _MusicListPageState extends State<MusicListPage> with WidgetsBindingObserver {
  static const TextStyle _metaTextStyle = TextStyle(
    fontSize: 12,
    color: Colors.grey,
  );
  static const _prefsKey = 'selected_sources';
  static const _prefsKeySize = 'search_size';
  static const _prefsKeyQuality = 'audio_quality';
  static const _prefsKeyHistory = 'search_history';
  static const int _maxHistoryCount = 5;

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
  final _sources = ['QQ音乐', '网易云音乐'];
  final Set<String> _selectedSources = {};
  int _searchSize = 10;
  String _audioQuality = 'lowest';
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
    if (state == AppLifecycleState.resumed) {
      _hideKeyboard();
    }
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
          _selectedSources
              .addAll(savedSources.where((s) => _sources.contains(s)));
        }
        if (_selectedSources.isEmpty) {
          _selectedSources.add('QQ音乐');
        }
        if (savedSize != null && savedSize >= 5 && savedSize <= 50) {
          _searchSize = savedSize;
        }
        final savedQuality = prefs.getString(_prefsKeyQuality);
        if (savedQuality != null && savedQuality.isNotEmpty) {
          _audioQuality = savedQuality;
        }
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
    if (_searchHistory.length > _maxHistoryCount) {
      _searchHistory = _searchHistory.sublist(0, _maxHistoryCount);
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
        title: const Text('音乐下载器'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            onPressed: _openSettings,
            tooltip: '设置',
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 8),
          // 搜索栏
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _buildSearchField(),
          ),
          const SizedBox(height: 8),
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
    // 设置页已自动保存，重新加载即可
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
                cursorColor: Colors.blue,
                textInputAction: TextInputAction.search,
                onSubmitted: (value) => _handleSubmit(value.trim()),
                decoration: InputDecoration(
                  hintText: '关键词或歌单链接',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  suffixIcon: _controller.text.isNotEmpty || _isSearching
                      ? IconButton(
                          icon: const Icon(Icons.clear, size: 20),
                          onPressed: _clearSearch,
                        )
                      : null,
                ),
                style: const TextStyle(fontSize: 15),
              ),
            ),
            const SizedBox(width: 6),
            ElevatedButton(
              onPressed: _isSearching
                  ? null
                  : () => _handleSubmit(_controller.text.trim()),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.blue.shade200,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                textStyle: const TextStyle(fontSize: 13),
              ),
              child: Text(_isSearching ? '搜索中...' : '立即搜索'),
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
      margin: const EdgeInsets.only(top: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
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
          ..._searchHistory.map((keyword) => _buildHistoryItem(keyword)),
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
              child: const Text('清空历史'),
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
          const SizedBox(width: 12),
          Icon(Icons.history, size: 16, color: Colors.grey.shade400),
          const SizedBox(width: 8),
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
                  style: const TextStyle(fontSize: 14, color: Colors.black87),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close, size: 16, color: Colors.grey.shade400),
            onPressed: () => _removeHistoryItem(keyword),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          const SizedBox(width: 4),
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
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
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
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(strokeWidth: 3),
                ),
                const SizedBox(height: 20),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.black87,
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
    if (mounted) {
      Navigator.of(context, rootNavigator: true).pop();
    }
  }

  // ======================== 搜索 ========================
  Future<void> _search(String keyword) async {
    _hideKeyboard();
    _addToHistory(keyword);
    _showLoadingDialog('正在搜索...');
    await Future.delayed(const Duration(milliseconds: 50));
    setState(() {
      _isSearching = true;
      _errorMessage = null;
      _selectedIds.clear();
      _isMultiSelectMode = false;
    });

    try {
      final response = await PythonBridge.search(keyword,
          sources: _selectedSources.toList(), searchSize: _searchSize, quality: _audioQuality);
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
      AppLogger.error('搜索失败', e);
      _dismissLoadingDialog();
      _hideKeyboard();
      setState(() {
        _isSearching = false;
        _errorMessage = _extractBrief(e.message);
      });
    } catch (e) {
      AppLogger.error('搜索异常', e);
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
      if (line.isNotEmpty && !line.startsWith('File ')) {
        return line;
      }
    }
    return raw.length > 120 ? '${raw.substring(0, 120)}...' : raw;
  }

  // ======================== 主体区域 ========================
  Widget _buildBody() {
    if (_errorMessage != null) {
      return _buildErrorView();
    }
    if (_songs.isEmpty && !_isSearching) {
      return _buildEmptyView();
    }
    if (_songs.isEmpty) {
      return const SizedBox.shrink();
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _songs.length,
      separatorBuilder: (_, __) =>
          Divider(height: 0.5, thickness: 0.5, color: Colors.grey.shade300),
      itemBuilder: (context, index) =>
          _buildSongTile(_songs[index], index),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.music_note, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            '输入关键词或歌单链接搜索',
            style: TextStyle(fontSize: 15, color: Colors.grey.shade500),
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
            Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
            const SizedBox(height: 12),
            const Text(
              '搜索失败',
              style: TextStyle(fontSize: 15, color: Colors.red),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => _handleSubmit(_controller.text.trim()),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('重试'),
            ),
          ],
        ),
      ),
    );
  }

  // ======================== 歌曲条目 ========================
  Widget _buildSongTile(SongInfo song, int index) {
    final isSelected = _selectedIds.contains(index);

    // 多选模式：显示复选框，点击切换选中
    if (_isMultiSelectMode) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Checkbox(
            value: isSelected,
            onChanged: (selected) {
              setState(() {
                if (selected == true) {
                  _selectedIds.add(index);
                } else {
                  _selectedIds.remove(index);
                }
              });
            },
            side: BorderSide(
              color: isSelected ? Colors.blue : Colors.grey.shade300,
              width: 1.5,
            ),
            fillColor: WidgetStateProperty.resolveWith<Color>((states) {
              if (states.contains(WidgetState.selected)) return Colors.blue;
              return Colors.transparent;
            }),
            checkColor: Colors.white,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
          Expanded(child: _buildSongContent(song)),
        ],
      );
    }

    // 普通模式：无复选框，点击弹出下载菜单，长按进入多选
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _showSongMenu(song),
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
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      child: Row(
        children: [
          _buildCover(song),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  song.displayTitle,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                _buildMetaRow(song),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showSongMenu(SongInfo song) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('下载'),
              subtitle: Text(song.displayTitle),
              onTap: () {
                Navigator.pop(ctx);
                _downloadSong(song);
              },
            ),
            ListTile(
              leading: const Icon(Icons.checklist),
              title: const Text('多选下载'),
              subtitle: const Text('进入多选模式'),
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
              title: Text('歌手: ${song.singers}'),
              subtitle: Text('专辑: ${SongInfo.isValid(song.album) ? song.album! : '未知'}'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCover(SongInfo song) {
    final coverUrl = song.coverUrl;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(6),
      ),
      child: coverUrl != null &&
              coverUrl.isNotEmpty &&
              coverUrl.startsWith('http')
          ? ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.network(
                coverUrl,
                width: 48,
                height: 48,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => Icon(
                  Icons.music_note,
                  color: Colors.blue.shade400,
                  size: 24,
                ),
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.blue.shade300,
                      ),
                    ),
                  );
                },
              ),
            )
          : Icon(
              Icons.music_note,
              color: Colors.blue.shade400,
              size: 24,
            ),
    );
  }

  Widget _buildMetaRow(SongInfo song) {
    final List<Widget> children = [];

    if (SongInfo.isValid(song.album)) {
      children.add(Text(song.album!, style: _metaTextStyle));
    }
    if (SongInfo.isValid(song.ext)) {
      if (children.isNotEmpty) {
        children.add(const Text(' · ', style: _metaTextStyle));
      }
      children.add(Text(song.ext!, style: _metaTextStyle));
    }
    if (SongInfo.isValid(song.fileSize)) {
      if (children.isNotEmpty) {
        children.add(const Text(' · ', style: _metaTextStyle));
      }
      children.add(Text(song.fileSize!, style: _metaTextStyle));
    }
    if (SongInfo.isValid(song.duration)) {
      if (children.isNotEmpty) {
        children.add(const Text(' · ', style: _metaTextStyle));
      }
      children.add(Text(song.duration!, style: _metaTextStyle));
    }
    if (SongInfo.isValid(song.source)) {
      if (children.isNotEmpty) {
        children.add(const Text(' ', style: _metaTextStyle));
      }
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(
            color: Colors.blue.shade50,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            song.source!,
            style: TextStyle(
              fontSize: 9,
              color: Colors.blue.shade700,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return Wrap(spacing: 2, runSpacing: 2, children: children);
  }

  // ======================== 底部批量操作栏 ========================
  Widget _buildBottomBar() {
    final selectedCount = _selectedIds.length;
    final allSelected = selectedCount == _songs.length;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade200)),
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
              icon: const Icon(Icons.close, size: 18),
              label: const Text('取消'),
              style: TextButton.styleFrom(foregroundColor: Colors.grey),
            ),
            GestureDetector(
              onTap: () {
                setState(() {
                  if (allSelected) {
                    _selectedIds.clear();
                  } else {
                    for (var i = 0; i < _songs.length; i++) {
                      _selectedIds.add(i);
                    }
                  }
                });
              },
              child: Text(
                allSelected ? '取消全选' : '全选',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.blue.shade700,
                ),
              ),
            ),
            const Spacer(),
            Text(
              '已选 $selectedCount 首',
              style: const TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(width: 12),
            ElevatedButton.icon(
              onPressed: selectedCount > 0 && !_isDownloading
                  ? () => _batchDownload()
                  : null,
              icon: _isDownloading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download, size: 18),
              label: Text(_isDownloading ? '下载中...' : '下载选中'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.blue.shade200,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
    _showLoadingDialog('正在下载...');
    await Future.delayed(const Duration(milliseconds: 50));
    try {
      final result = await PythonBridge.download(song, quality: _audioQuality);
      _dismissLoadingDialog();
      if (!mounted) return;
      if (result.isOk) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('下载完成: ${result.savePath ?? ""}'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('下载失败: ${result.error ?? "未知错误"}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      AppLogger.error('下载异常', e);
      _dismissLoadingDialog();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('下载异常: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _batchDownload() async {
    if (_selectedIds.isEmpty) return;

    final selectedSongs =
        _selectedIds.map((i) => _songs[i]).toList();

    _showLoadingDialog('正在下载 ${selectedSongs.length} 首...');
    await Future.delayed(const Duration(milliseconds: 50));
    setState(() => _isDownloading = true);

    try {
      final result = await PythonBridge.batchDownload(selectedSongs, quality: _audioQuality);
      _dismissLoadingDialog();
      if (!mounted) return;
      setState(() => _isDownloading = false);

      final failed =
          result.results.where((r) => !r.isOk).toList();
      if (failed.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('下载完成！成功 ${result.okCount}/${result.totalCount} 首'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '下载完成：成功 ${result.okCount} 首，失败 ${failed.length} 首'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      AppLogger.error('批量下载异常', e);
      _dismissLoadingDialog();
      if (!mounted) return;
      setState(() => _isDownloading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('批量下载异常: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}
