import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'constants.dart';
import 'logger.dart';
import 'music_model.dart';

// ---- LRC Parser ----

class _LrcLine {
  final Duration time;
  final String text;
  const _LrcLine(this.time, this.text);
}

List<_LrcLine> _parseLrc(String? raw) {
  if (raw == null || raw.isEmpty) return [];
  final lines = <_LrcLine>[];
  final reg = RegExp(r'^\[(\d{2}):(\d{2}(?:\.\d+)?)\](.*)');
  for (final line in raw.split('\n')) {
    final m = reg.firstMatch(line.trim());
    if (m == null) continue;
    final min = int.tryParse(m.group(1)!) ?? 0;
    final sec = double.tryParse(m.group(2)!) ?? 0;
    final text = m.group(3)!.trim();
    if (text.isEmpty) continue;
    lines.add(_LrcLine(
      Duration(milliseconds: (min * 60000 + (sec * 1000).round())),
      text,
    ));
  }
  lines.sort((a, b) => a.time.compareTo(b.time));
  return lines;
}

// ---- PlayerPage ----

enum _PlayMode { sequential, repeatOne, shuffle }

class PlayerPage extends StatefulWidget {
  final SongInfo song;
  final List<SongInfo> playlist;
  final int initialIndex;

  const PlayerPage({
    super.key,
    required this.song,
    required this.playlist,
    required this.initialIndex,
  });

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  late final AudioPlayer _player;
  late SongInfo _currentSong;
  late int _currentIndex;
  late List<_LrcLine> _lyrics;

  bool _isReady = false;
  bool _isTransitioning = false;
  bool _showLyrics = false;
  String _error = '';
  int _lastLyricIndex = -1;
  _PlayMode _playMode = _PlayMode.sequential;
  List<int> _shuffledIndices = [];
  final _lyricScroll = ScrollController();

  // ---- Lifecycle ----

  @override
  void initState() {
    super.initState();
    _currentSong = widget.song;
    _currentIndex = widget.initialIndex;
    _lyrics = _parseLrc(_currentSong.lyric);
    _player = AudioPlayer();
    _player.playerStateStream.listen(_onStateChanged);
    AppLogger.info('Player: init ${_currentSong.displayTitle} idx=$_currentIndex');
    _loadSong();
  }

  @override
  void dispose() {
    AppLogger.info('Player: dispose ${_currentSong.displayTitle}');
    _player.playerStateStream.drain();
    _player.dispose();
    _lyricScroll.dispose();
    super.dispose();
  }

  void _onStateChanged(PlayerState state) {
    if (state.processingState == ProcessingState.completed && !_isTransitioning) {
      _isTransitioning = true;
      if (_playMode == _PlayMode.repeatOne) {
        AppLogger.info('Player: repeat one');
        _player.seek(Duration.zero);
        _player.play();
        _isTransitioning = false;
      } else {
        AppLogger.info('Player: completed, auto-next');
        _playNext();
      }
    }
  }

  // ---- Song loading ----

  Future<void> _loadSong() async {
    final title = _currentSong.displayTitle;
    try {
      final url = _currentSong.downloadUrl;
      if (url == null || url.isEmpty || !url.startsWith('http')) {
        AppLogger.error('Player: invalid URL for $title');
        setState(() => _error = '无效的播放链接');
        return;
      }
      AppLogger.info('Player: loading $title');
      setState(() {
        _isReady = false;
        _error = '';
        _lyrics = _parseLrc(_currentSong.lyric);
        _lastLyricIndex = -1;
        if (_lyricScroll.hasClients) _lyricScroll.jumpTo(0);
      });
      await _player.stop();
      await _player.setAudioSource(AudioSource.uri(Uri.parse(url)));
      _isTransitioning = false;
      setState(() => _isReady = true);
      _player.play();
      AppLogger.info('Player: playing $title');
    } catch (e) {
      AppLogger.error('Player: load failed $title', e);
      _isTransitioning = false;
      setState(() => _error = '播放失败: $e');
    }
  }

  void _playPrevious() {
    final prev = _prevIndex;
    if (prev != null) {
      _currentIndex = prev;
      _currentSong = widget.playlist[_currentIndex];
      AppLogger.info('Player: prev -> ${_currentSong.displayTitle}');
      _loadSong();
    }
  }

  void _playNext() {
    final next = _nextIndex;
    if (next != null) {
      _currentIndex = next;
      _currentSong = widget.playlist[_currentIndex];
      AppLogger.info('Player: next -> ${_currentSong.displayTitle}');
      _loadSong();
    }
  }

  int? get _prevIndex {
    final total = widget.playlist.length;
    if (_playMode == _PlayMode.shuffle && _shuffledIndices.isNotEmpty) {
      final pos = _shuffledIndices.indexOf(_currentIndex);
      return pos > 0 ? _shuffledIndices[pos - 1] : null;
    }
    return _currentIndex > 0 ? _currentIndex - 1 : null;
  }

  int? get _nextIndex {
    final total = widget.playlist.length;
    if (_playMode == _PlayMode.shuffle && _shuffledIndices.isNotEmpty) {
      final pos = _shuffledIndices.indexOf(_currentIndex);
      return pos < _shuffledIndices.length - 1 ? _shuffledIndices[pos + 1] : null;
    }
    return _currentIndex < total - 1 ? _currentIndex + 1 : null;
  }

  void _togglePlayMode() {
    setState(() {
      switch (_playMode) {
        case _PlayMode.sequential:
          _playMode = _PlayMode.repeatOne;
          break;
        case _PlayMode.repeatOne:
          _playMode = _PlayMode.shuffle;
          _shuffledIndices = List.generate(
            widget.playlist.length,
            (i) => i,
          )..shuffle();
          break;
        case _PlayMode.shuffle:
          _playMode = _PlayMode.sequential;
          _shuffledIndices = [];
          break;
      }
    });
  }

  String get _playModeTooltip {
    switch (_playMode) {
      case _PlayMode.sequential:
        return AppConstants.labelSequential;
      case _PlayMode.repeatOne:
        return AppConstants.labelRepeatOne;
      case _PlayMode.shuffle:
        return AppConstants.labelShuffle;
    }
  }

  bool get _hasPrev => _prevIndex != null;
  bool get _hasNext => _nextIndex != null;

  // ---- Helpers ----

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  int _currentLyricIndex(Duration position) {
    for (var i = _lyrics.length - 1; i >= 0; i--) {
      if (position >= _lyrics[i].time) return i;
    }
    return 0;
  }

  void _scrollToLine(int index) {
    if (!_lyricScroll.hasClients || _lyrics.isEmpty) return;
    final offset = (index * AppConstants.lyricsLineHeight)
        .clamp(0.0, _lyricScroll.position.maxScrollExtent);
    _lyricScroll.animateTo(
      offset - 60,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  // ---- UI ----

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.colorWhite,
      appBar: AppBar(
        title: const Text(AppConstants.playerTitle),
        backgroundColor: AppConstants.colorWhite,
        surfaceTintColor: AppConstants.colorWhite,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(
              switch (_playMode) {
                _PlayMode.sequential => Icons.repeat,
                _PlayMode.repeatOne => Icons.repeat_one,
                _PlayMode.shuffle => Icons.shuffle,
              },
              size: 24,
            ),
            color: AppConstants.colorBlue,
            tooltip: _playModeTooltip,
            onPressed: _togglePlayMode,
          ),
          IconButton(
            icon: Icon(
              _showLyrics ? Icons.lyrics : Icons.lyrics_outlined,
              color: _showLyrics
                  ? AppConstants.colorBlue
                  : AppConstants.colorGrey500,
            ),
            tooltip: AppConstants.labelLyrics,
            onPressed: () => setState(() => _showLyrics = !_showLyrics),
          ),
        ],
      ),
      body: SafeArea(
        child: _isReady ? _buildPlayer() : _buildLoading(),
      ),
    );
  }

  Widget _buildLoading() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                _error,
                style: const TextStyle(color: AppConstants.colorRed),
                textAlign: TextAlign.center,
              ),
            ),
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(
            _currentSong.displayTitle,
            style: AppConstants.textSongTitle,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildPlayer() {
    final coverUrl = _currentSong.coverUrl;

    return Column(
      children: [
        // 主内容区
        if (_showLyrics)
          Expanded(child: _buildLyricsPanel())
        else ...[
          const Spacer(flex: 1),
          _buildSongInfo(coverUrl),
          const Spacer(flex: 2),
        ],
        // 进度条
        _buildProgressBar(),
        const SizedBox(height: 20),
        // 控制栏
        _buildControls(),
        const SizedBox(height: 28),
      ],
    );
  }

  Widget _buildSongInfo(String? coverUrl) {
    return SingleChildScrollView(
      child: Column(
        children: [
          const SizedBox(height: 16),
          // 封面（点击切换歌词）
          GestureDetector(
            onTap: () => setState(() => _showLyrics = !_showLyrics),
            child: Container(
              width: AppConstants.playerCoverSize,
              height: AppConstants.playerCoverSize,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: AppConstants.colorGrey200,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: coverUrl != null &&
                      coverUrl.isNotEmpty &&
                      coverUrl.startsWith('http')
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.network(
                        coverUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Icon(
                          Icons.music_note,
                          size: 80,
                          color: AppConstants.colorBlue400,
                        ),
                      ),
                    )
                  : Icon(
                      Icons.music_note,
                      size: 80,
                      color: AppConstants.colorBlue400,
                    ),
            ),
          ),
          const SizedBox(height: 24),
          // 歌名 / 歌手
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              _currentSong.displayTitle,
              style: AppConstants.textSongTitle,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (SongInfo.isValid(_currentSong.album)) ...[
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                '${AppConstants.albumLabel}${_currentSong.album}',
                style: AppConstants.textMeta,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProgressBar() {
    return StreamBuilder<Duration>(
          stream: _player.positionStream,
          builder: (context, snapshot) {
            final position = snapshot.data ?? Duration.zero;
            final duration = _player.duration ?? Duration.zero;
            return Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppConstants.playerPadding),
              child: Column(
                children: [
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: AppConstants.colorBlue,
                      thumbColor: AppConstants.colorBlue,
                      inactiveTrackColor: AppConstants.colorGrey300,
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 6),
                      trackHeight: 3,
                    ),
                    child: Slider(
                      value: position.inMilliseconds
                          .toDouble()
                          .clamp(0, duration.inMilliseconds.toDouble()),
                      max: duration.inMilliseconds.toDouble(),
                      onChanged: (v) {
                        _player.seek(Duration(milliseconds: v.toInt()));
                      },
                      onChangeEnd: (v) {
                        if (!_isReady) return;
                        _player.seek(Duration(milliseconds: v.toInt()));
                        _player.play();
                      },
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(_formatDuration(position),
                          style: AppConstants.textMeta),
                      Text(_formatDuration(duration),
                          style: AppConstants.textMeta),
                    ],
                  ),
                ],
              ),
            );
          },
        );
  }

  Widget _buildControls() {
    return StreamBuilder<PlayerState>(
      stream: _player.playerStateStream,
      builder: (context, snapshot) {
        final state = snapshot.data;
        final playing = state?.playing ?? false;
        final processing = state?.processingState ?? ProcessingState.idle;
        final isLoading = processing == ProcessingState.loading ||
            processing == ProcessingState.buffering;

        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 上一首
            _ControlBtn(
              icon: Icons.skip_previous,
              size: AppConstants.playerControlSizeSmall,
              enabled: _hasPrev,
              onTap: _hasPrev ? _playPrevious : null,
            ),
            const SizedBox(width: 24),
            // 播放/暂停
            Container(
              width: AppConstants.playerControlSize + 8,
              height: AppConstants.playerControlSize + 8,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppConstants.colorBlue,
              ),
              child: isLoading
                  ? const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppConstants.colorWhite,
                        ),
                      ),
                    )
                  : IconButton(
                      icon: Icon(
                        playing ? Icons.pause : Icons.play_arrow,
                        color: AppConstants.colorWhite,
                        size: 28,
                      ),
                      onPressed: playing ? _player.pause : _player.play,
                    ),
            ),
            const SizedBox(width: 24),
            // 下一首
            _ControlBtn(
              icon: Icons.skip_next,
              size: AppConstants.playerControlSizeSmall,
              enabled: _hasNext,
              onTap: _hasNext ? _playNext : null,
            ),
          ],
        );
      },
    );
  }

  Widget _buildLyricsPanel() {
    if (_lyrics.isEmpty) {
      return Center(
        child: Text(
          AppConstants.labelNoLyrics,
          style: TextStyle(
            fontSize: AppConstants.lyricsFontSize,
            color: AppConstants.colorGrey400,
          ),
        ),
      );
    }

    return StreamBuilder<Duration>(
      stream: _player.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final active = _currentLyricIndex(position);

        // Auto-scroll only when active line changes
        if (active != _lastLyricIndex) {
          _lastLyricIndex = active;
          WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToLine(active));
        }

        return ListView.builder(
          controller: _lyricScroll,
          padding: const EdgeInsets.symmetric(
            horizontal: 32,
            vertical: 24,
          ),
          itemCount: _lyrics.length,
          itemBuilder: (_, i) {
            final isActive = i == active;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _player.seek(_lyrics[i].time);
                _player.play();
                _lastLyricIndex = -1;
                _scrollToLine(i);
              },
              child: SizedBox(
                height: AppConstants.lyricsLineHeight,
                child: Center(
                  child: Text(
                    _lyrics[i].text,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: isActive
                          ? AppConstants.lyricsActiveFontSize
                          : AppConstants.lyricsFontSize,
                      fontWeight:
                          isActive ? FontWeight.w600 : FontWeight.normal,
                      color: isActive
                          ? AppConstants.colorBlue
                          : AppConstants.colorGrey500,
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

// ---- 控制按钮组件 ----

class _ControlBtn extends StatelessWidget {
  final IconData icon;
  final double size;
  final bool enabled;
  final VoidCallback? onTap;

  const _ControlBtn({
    required this.icon,
    required this.size,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon, size: size),
      color:
          enabled ? AppConstants.colorBlue : AppConstants.colorBlue200,
      onPressed: onTap,
    );
  }
}
