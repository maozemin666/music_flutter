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
  static const TextStyle _dotStyle = TextStyle(color: Colors.grey);
  final _controller = TextEditingController();
  List<Song> _songs = [];
  bool _isSearching = false;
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: _buildSourceSelector(),
          ),
          Padding(
            padding: const EdgeInsetsGeometry.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            child: _buildSearchField(),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildSourceSelector() {
    return Row(
      children: [
        const Text(
          '选择音乐源',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
        ),
        const SizedBox(width: 12),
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
                  color: isSelected ? Colors.blue.shade900 : Colors.black87,
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField() {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            cursorColor: Colors.blue,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) {
              if (value.trim().isNotEmpty) _search(value.trim());
            },
            decoration: InputDecoration(
              hintText: '关键词或歌单链接',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(30),
                borderSide: BorderSide.none,
              ),
              filled: true,
              fillColor: Colors.grey.shade100,
              contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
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
          onPressed: () {
            final text = _controller.text.trim();
            if (text.isNotEmpty) _search(text);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(30),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            textStyle: const TextStyle(fontSize: 14),
          ),
          child: const Text('立即搜索'),
        ),
      ],
    );
  }

  void _clearSearch() {
    _controller.clear();
    setState(() {
      _songs = [];
      _errorMessage = null;
    });
  }

  Future<void> _search(String keyword) async {
    setState(() {
      _isSearching = true;
      _errorMessage = null;
    });

    try {
      final response = await PythonBridge.search(keyword);
      final allSongs = <Song>[];
      for (final entry in response.entries) {
        allSongs.addAll(
          entry.value.map((r) => Song.fromSongResult(r.toJson())),
        );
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
    } catch (e) {
      setState(() {
        _isSearching = false;
        _errorMessage = e.toString();
      });
    }
  }

  /// 从 Python traceback 中提取最后一行有意义的信息.
  String _extractBrief(String raw) {
    final lines = raw.split('\n');
    // 从后往前找第一个非空行
    for (var i = lines.length - 1; i >= 0; i--) {
      final line = lines[i].trim();
      if (line.isNotEmpty && !line.startsWith('File ')) {
        return line;
      }
    }
    return raw.length > 120 ? '${raw.substring(0, 120)}...' : raw;
  }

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
      itemBuilder: (context, index) => _buildSongTile(_songs[index], index),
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
            '\u8F93\u5165\u5173\u952E\u8BCD\u641C\u7D22QQ\u97F3\u4E50',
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
            Text(
              '\u641C\u7D22\u5931\u8D25',
              style: TextStyle(fontSize: 15, color: Colors.red.shade400),
            ),
            const SizedBox(height: 8),
            Text(
              _errorMessage ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () => _search(_controller.text.trim()),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('\u91CD\u8BD5'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSongTile(Song song, int index) {
    final isSelected = _selectedIds.contains(index);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // 复选框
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
            color: isSelected ? Colors.blue : Colors.grey.shade200,
            width: 1.5,
          ),
          fillColor: MaterialStateProperty.resolveWith<Color>((states) {
            if (states.contains(MaterialState.selected)) {
              return Colors.blue;
            }
            return Colors.transparent; // 未选中背景完全透明
          }),
          checkColor: Colors.white,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
        // 内容区域（可点击弹出菜单）
        Expanded(
          child: InkWell(
            onTap: () => _showSongMenu(song),
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(
                children: [
                  // 封面占位
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      Icons.music_note,
                      color: Colors.blue.shade400,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  // 信息列
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${song.name} - ${song.artist}',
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
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMetaRow(Song song) {
    final List<Widget> children = [];

    // 辅助函数：判断字符串是否有效（非null、非空、非"NULL"）
    bool isValid(String? value) {
      return value != null && value.isNotEmpty && value != 'NULL';
    }

    if (isValid(song.album)) {
      children.add(Text(song.album!, style: _metaTextStyle));
    }
    if (isValid(song.ext)) {
      if (children.isNotEmpty) children.add(const Text('·', style: _dotStyle));
      children.add(Text(song.ext!, style: _metaTextStyle));
    }
    if (isValid(song.fileSize)) {
      if (children.isNotEmpty) children.add(const Text('·', style: _dotStyle));
      children.add(Text(song.fileSize!, style: _metaTextStyle));
    }
    if (isValid(song.duration)) {
      if (children.isNotEmpty) children.add(const Text('·', style: _dotStyle));
      children.add(Text(song.duration!, style: _metaTextStyle));
    }
    if (isValid(song.source)) {
      if (children.isNotEmpty) children.add(const Text('·', style: _dotStyle));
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
    return Wrap(spacing: 4, runSpacing: 2, children: children);
  }

  void _showSongMenu(Song song) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('\u4E0B\u8F7D'),
              subtitle: Text(song.name),
              onTap: () {
                Navigator.pop(ctx);
                _downloadSong(song);
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text('\u6B4C\u624B: ${song.artist}'),
              subtitle: song.album != null
                  ? Text('\u4E13\u8F91: ${song.album}')
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadSong(Song song) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('\u5F00\u59CB\u4E0B\u8F7D...')),
    );
    try {
      final result = await PythonBridge.download(
        SongResult.fromJson(song.toJson()),
      );
      if (result.isOk) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('\u4E0B\u8F7D\u5B8C\u6210: ${result.savePath ?? ""}'),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('\u4E0B\u8F7D\u5931\u8D25: ${result.error ?? ""}'),
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('\u4E0B\u8F7D\u5F02\u5E38: $e')));
    }
  }
}
