import 'dart:convert';

import 'package:flutter/material.dart';

import 'music_model.dart';
import 'python_bridge.dart';

class MusicListPage extends StatefulWidget {
  const MusicListPage({super.key});

  @override
  State<MusicListPage> createState() => _MusicListPageState();
}

/// 单个歌曲来源的搜索结果分组.
class _SourceGroup {
  final String sourceName;
  final List<Song> songs;

  const _SourceGroup({required this.sourceName, required this.songs});
}

class _MusicListPageState extends State<MusicListPage> {
  String _searchKeyword = '';
  List<_SourceGroup> _sourceGroups = [];
  bool _isSearching = false;
  String? _errorMessage;

  List<Song> get _allSongs =>
      _sourceGroups.expand((g) => g.songs).toList();

  List<Song> get _filteredSongs {
    if (_searchKeyword.trim().isEmpty) return _allSongs;
    final lower = _searchKeyword.toLowerCase();
    return _allSongs.where((s) {
      return s.name.toLowerCase().contains(lower) ||
          s.artist.toLowerCase().contains(lower);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final filteredList = _filteredSongs;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _buildSearchBar(),
            const SizedBox(height: 8),
            Expanded(
              child: _buildBody(filteredList),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(List<Song> songs) {
    if (_isSearching) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return _buildErrorView();
    }
    if (songs.isEmpty && _searchKeyword.isNotEmpty) {
      return _buildEmptyView();
    }
    if (songs.isEmpty) {
      return _buildWelcomeView();
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: songs.length,
      separatorBuilder: (_, __) =>
          const Divider(height: 1, thickness: 0.5, indent: 56),
      itemBuilder: (context, index) {
        return _buildSongTile(songs[index]);
      },
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade200, width: 1),
        ),
        child: TextField(
          onChanged: (value) {
            setState(() => _searchKeyword = value);
          },
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) _performSearch(value.trim());
          },
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: '搜索歌曲...',
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 15),
            prefixIcon: Icon(Icons.search, color: Colors.grey.shade500, size: 22),
            suffixIcon: _searchKeyword.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.clear, color: Colors.grey.shade500, size: 20),
                    onPressed: () {
                      setState(() {
                        _searchKeyword = '';
                        _sourceGroups = [];
                        _errorMessage = null;
                      });
                    },
                  )
                : null,
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
      ),
    );
  }

  Future<void> _performSearch(String keyword) async {
    setState(() {
      _isSearching = true;
      _errorMessage = null;
      _sourceGroups = [];
    });
    try {
      final response = await PythonBridge.search(keyword);
      final groups = <_SourceGroup>[];
      for (final entry in response.entries) {
        if (entry.value.isNotEmpty) {
          final songs = entry.value
              .map((r) => Song.fromSongResult(r.toJson()))
              .toList();
          groups.add(_SourceGroup(sourceName: entry.key, songs: songs));
        }
      }
      setState(() {
        _sourceGroups = groups;
        _isSearching = false;
      });
    } catch (e) {
      setState(() {
        _isSearching = false;
        _errorMessage = e.toString();
      });
    }
  }

  Widget _buildWelcomeView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.search, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            '输入关键词搜索歌曲',
            style: TextStyle(fontSize: 15, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.music_off, size: 64, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            '没有找到相关歌曲',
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
            onPressed: () {
              if (_searchKeyword.trim().isNotEmpty) {
                _performSearch(_searchKeyword.trim());
              }
            },
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('重试'),
          ),
        ],
      ),
    );
  }

  Widget _buildSongTile(Song song) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.blue.shade50,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.music_note, color: Colors.blue.shade400, size: 22),
      ),
      title: Text(
        song.name,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: Colors.black87,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        song.artist,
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
              subtitle: song.downloadUrl != null
                  ? Text(song.downloadUrl!)
                  : null,
              onTap: () {
                Navigator.pop(ctx);
                _downloadSong(song);
              },
            ),
            if (song.source != null)
              ListTile(
                leading: const Icon(Icons.source),
                title: Text('来源: ${song.source}'),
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
          SnackBar(content: Text('下载完成: ${result.savePath ?? ""}')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('下载失败: ${result.error ?? ""}')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('下载异常: $e')),
      );
    }
  }
}
