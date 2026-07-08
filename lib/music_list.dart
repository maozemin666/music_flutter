import 'package:flutter/material.dart';

import 'music_model.dart';
import 'python_bridge.dart';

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
        hintText: '搜索QQ音乐',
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
    } catch (e) {
      setState(() {
        _isSearching = false;
        _errorMessage = e.toString();
      });
    }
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
            '输入关键词搜索QQ音乐',
            style: TextStyle(fontSize: 15, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline, size: 64, color: Colors.red.shade300),
          const SizedBox(height: 12),
          Text(
            '搜索失败',
            style: TextStyle(fontSize: 15, color: Colors.red.shade400),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              _errorMessage ?? '',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
          ),
          const SizedBox(height: 16),
          TextButton.icon(
            onPressed: () => _search(_controller.text.trim()),
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('重试'),
          ),
        ],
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
              'QQ',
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
              title: const Text('下载'),
              subtitle: Text(song.name),
              onTap: () {
                Navigator.pop(ctx);
                _downloadSong(song);
              },
            ),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: Text('歌手: '),
              subtitle: song.album != null ? Text('专辑: ') : null,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadSong(Song song) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('开始下载...')),
    );
    try {
      final result = await PythonBridge.download(
        SongResult.fromJson(song.toJson()),
      );
      if (result.isOk) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('下载完成: ')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('下载失败: ')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('下载异常: ')),
      );
    }
  }
}
