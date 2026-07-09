import 'package:flutter/material.dart';

import 'music_model.dart';
import 'python_bridge.dart';

/// 搜索关键字最小长度.
const _kMinKeywordLength = 1;

class MusicListPage extends StatefulWidget {
  const MusicListPage({super.key});

  @override
  State<MusicListPage> createState() => _MusicListPageState();
}

class _MusicListPageState extends State<MusicListPage> {
  final _controller = TextEditingController();
  List<Song> _songs = [];
  bool _isSearching = false;
  String? _errorMessage;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _buildSearchField(),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _controller,
      textInputAction: TextInputAction.search,
      onSubmitted: (value) {
        if (value.trim().isNotEmpty) _search(value.trim());
      },
      decoration: InputDecoration(
        hintText: '\u641C\u7D22QQ\u97F3\u4E50',
        border: InputBorder.none,
        suffixIcon: _controller.text.isNotEmpty || _isSearching
            ? IconButton(
                icon: const Icon(Icons.clear, size: 20),
                onPressed: _clearSearch,
              )
            : IconButton(
                icon: const Icon(Icons.search, size: 20),
                onPressed: () {
                  final text = _controller.text.trim();
                  if (text.isNotEmpty) _search(text);
                },
              ),
        contentPadding: EdgeInsets.zero,
      ),
      style: const TextStyle(fontSize: 16),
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
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: _songs.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 56),
      itemBuilder: (context, index) => _buildSongTile(_songs[index]),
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

  Widget _buildSongTile(Song song) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.music_note, color: Colors.blue.shade400, size: 22),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              song.name,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.green.shade200),
            ),
            child: Text(
              '\u0051\u0051',
              style: TextStyle(fontSize: 11, color: Colors.green.shade700),
            ),
          ),
        ],
      ),
      subtitle: Text(
        [song.artist, if (song.album != null) song.album].join(' - '),
        style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        song.duration,
        style: TextStyle(
          fontSize: 13,
          color: Colors.grey.shade500,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      onTap: () => _showSongMenu(song),
    );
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
              subtitle: song.album != null ? Text('\u4E13\u8F91: ${song.album}') : null,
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
          SnackBar(content: Text('\u4E0B\u8F7D\u5B8C\u6210: ${result.savePath ?? ""}')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('\u4E0B\u8F7D\u5931\u8D25: ${result.error ?? ""}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('\u4E0B\u8F7D\u5F02\u5E38: $e')),
      );
    }
  }
}
