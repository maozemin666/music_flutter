import 'package:flutter/material.dart';

import 'music_model.dart';
import 'python_bridge.dart';

class MusicListPage extends StatefulWidget {
  const MusicListPage({super.key});

  @override
  State<MusicListPage> createState() => _MusicListPageState();
}

class _MusicListPageState extends State<MusicListPage> {
  static const TextStyle _metaTextStyle = TextStyle(
    fontSize: 12,
    color: Colors.grey,
  );

  final _controller = TextEditingController();
  List<SongInfo> _songs = [];
  bool _isSearching = false;
  bool _isDownloading = false;
  String? _errorMessage;

  final Set<int> _selectedIds = {};
  final _sources = ['QQ音乐', '网易云音乐'];
  final Set<String> _selectedSources = {'QQ音乐'};

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('音乐下载器'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: _buildSourceSelector(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: _buildSearchField(),
          ),
          Expanded(child: _buildBody()),
          if (!_isSearching && _songs.isNotEmpty) _buildBottomBar(),
        ],
      ),
    );
  }

  // ======================== 音乐源选择器 ========================
  Widget _buildSourceSelector() {
    final allSelected = _selectedSources.length == _sources.length;
    return Row(
      children: [
        const Text(
          '选择音乐源',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
        ),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: () {
            setState(() {
              if (allSelected) {
                _selectedSources.clear();
              } else {
                _selectedSources.addAll(_sources);
              }
            });
          },
          child: Text(
            allSelected ? '取消' : '全选',
            style: TextStyle(
              fontSize: 13,
              color: Colors.blue.shade700,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            spacing: 8,
            children: _sources.map((source) {
              final isSelected = _selectedSources.contains(source);
              return ChoiceChip(
                label: Text(source),
                selected: isSelected,
                onSelected: (selected) {
                  setState(() {
                    if (selected) {
                      _selectedSources.add(source);
                    } else {
                      _selectedSources.remove(source);
                    }
                  });
                },
                selectedColor: Colors.blue.shade100,
                backgroundColor: Colors.grey.shade200,
                labelStyle: TextStyle(
                  color:
                      isSelected ? Colors.blue.shade900 : Colors.black87,
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ======================== 搜索框 ========================
  Widget _buildSearchField() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            cursorColor: Colors.blue,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) => _handleSubmit(value.trim()),
            decoration: InputDecoration(
              hintText: '关键词或歌单链接（QQ/网易云）',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: Colors.grey.shade100,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
        const SizedBox(width: 8),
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
                const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            textStyle: const TextStyle(fontSize: 14),
          ),
          child: Text(_isSearching ? '搜索中...' : '立即搜索'),
        ),
      ],
    );
  }

  void _handleSubmit(String text) {
    if (text.isEmpty) return;
    _search(text);
  }

  // ======================== 搜索 ========================
  Future<void> _search(String keyword) async {
    setState(() {
      _isSearching = true;
      _errorMessage = null;
      _selectedIds.clear();
    });

    try {
      final response = await PythonBridge.search(keyword,
          sources: _selectedSources.toList());
      final allSongs = <SongInfo>[];
      for (final entry in response.entries) {
        allSongs.addAll(entry.value);
      }
      setState(() {
        _songs = allSongs;
        _isSearching = false;
      });
    } on PythonBridgeException catch (e) {
      setState(() {
        _isSearching = false;
        _errorMessage = _extractBrief(e.message);
      });
      print(_errorMessage);
    } catch (e) {
      setState(() {
        _isSearching = false;
        _errorMessage = e.toString();
      });
    }
  }

  void _clearSearch() {
    _controller.clear();
    setState(() {
      _songs = [];
      _errorMessage = null;
      _selectedIds.clear();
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
    if (_isSearching) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return _buildErrorView();
    }
    if (_songs.isEmpty) {
      return _buildEmptyView();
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
            '输入关键词搜索 QQ音乐 / 网易云音乐',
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
            if (states.contains(WidgetState.selected)) {
              return Colors.blue;
            }
            return Colors.transparent;
          }),
          checkColor: Colors.white,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        Expanded(
          child: InkWell(
            onTap: () => _downloadSong(song),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  // 封面图片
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
                  // 下载图标
                  if (SongInfo.isValid(song.downloadUrl))
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(
                        Icons.download,
                        size: 20,
                        color: Colors.blue.shade400,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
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
        children.add(const Text(' · ', style: _metaTextStyle));
      }
      children.add(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(3),
          ),
          child: Text(
            song.source!,
            style: const TextStyle(
              fontSize: 9,
              color: Colors.grey,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    if (children.isEmpty) return const SizedBox.shrink();
    return Row(children: children);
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('开始下载: ${song.displayTitle}'),
        duration: const Duration(seconds: 2),
      ),
    );
    try {
      final result = await PythonBridge.download(song);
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

    setState(() => _isDownloading = true);

    final selectedSongs =
        _selectedIds.map((i) => _songs[i]).toList();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('开始批量下载 ${selectedSongs.length} 首歌曲...'),
        duration: const Duration(seconds: 2),
      ),
    );

    try {
      final result = await PythonBridge.batchDownload(selectedSongs);
      if (!mounted) return;
      setState(() => _isDownloading = false);

      final failed =
          result.results.where((r) => !r.isOk).toList();
      if (failed.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('全部下载完成！成功 ${result.okCount}/${result.totalCount} 首'),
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
