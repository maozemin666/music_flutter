import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';

import 'constants.dart';
import 'music_model.dart';

class PlayerPage extends StatefulWidget {
  final SongInfo song;

  const PlayerPage({super.key, required this.song});

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  final _player = AudioPlayer();
  bool _isReady = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _initPlayer();
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  Future<void> _initPlayer() async {
    try {
      final url = widget.song.downloadUrl;
      if (url == null || url.isEmpty || !url.startsWith('http')) {
        setState(() => _error = '无效的播放链接');
        return;
      }
      await _player.setAudioSource(AudioSource.uri(Uri.parse(url)));
      setState(() => _isReady = true);
      _player.play();
    } catch (e) {
      setState(() => _error = '播放失败: $e');
    }
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppConstants.colorWhite,
      appBar: AppBar(
        title: const Text(AppConstants.playerTitle),
        backgroundColor: AppConstants.colorWhite,
        surfaceTintColor: AppConstants.colorWhite,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppConstants.playerPadding),
          child: _isReady ? _buildPlayer() : _buildLoading(),
        ),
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
          Text(widget.song.displayTitle, style: AppConstants.textSongTitle),
        ],
      ),
    );
  }

  Widget _buildPlayer() {
    final coverUrl = widget.song.coverUrl;

    return Column(
      children: [
        const Spacer(),
        // 封面
        Container(
          width: AppConstants.playerCoverSize,
          height: AppConstants.playerCoverSize,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppConstants.colorGrey200,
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
        const SizedBox(height: 32),
        // 歌名 / 歌手
        Text(
          widget.song.displayTitle,
          style: AppConstants.textSongTitle,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        if (SongInfo.isValid(widget.song.album)) ...[
          const SizedBox(height: 4),
          Text(
            '${AppConstants.albumLabel}${widget.song.album}',
            style: AppConstants.textMeta,
          ),
        ],
        const SizedBox(height: 24),
        // 进度条
        StreamBuilder<Duration>(
          stream: _player.positionStream,
          builder: (context, snapshot) {
            final position = snapshot.data ?? Duration.zero;
            final duration = _player.duration ?? Duration.zero;
            return Column(
              children: [
                SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    activeTrackColor: AppConstants.colorBlue,
                    thumbColor: AppConstants.colorBlue,
                    inactiveTrackColor: AppConstants.colorGrey300,
                  ),
                  child: Slider(
                    value: position.inMilliseconds
                        .toDouble()
                        .clamp(0, duration.inMilliseconds.toDouble()),
                    max: duration.inMilliseconds.toDouble(),
                    onChanged: (v) {
                      _player.seek(Duration(milliseconds: v.toInt()));
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppConstants.playerPadding,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(position),
                        style: AppConstants.textMeta,
                      ),
                      Text(
                        _formatDuration(duration),
                        style: AppConstants.textMeta,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        // 播放控制
        StreamBuilder<PlayerState>(
          stream: _player.playerStateStream,
          builder: (context, snapshot) {
            final state = snapshot.data;
            final playing = state?.playing ?? false;
            final processing = state?.processingState ?? ProcessingState.idle;

            Widget icon;
            VoidCallback? action;

            if (processing == ProcessingState.loading ||
                processing == ProcessingState.buffering) {
              icon = const SizedBox(
                width: AppConstants.playerControlSize,
                height: AppConstants.playerControlSize,
                child: CircularProgressIndicator(strokeWidth: 3),
              );
            } else if (playing) {
              icon = const Icon(Icons.pause_circle,
                  size: AppConstants.playerControlSize);
              action = () => _player.pause();
            } else {
              icon = const Icon(Icons.play_circle,
                  size: AppConstants.playerControlSize);
              action = () => _player.play();
            }

            return GestureDetector(
              onTap: action,
              child: IconTheme(
                data: const IconThemeData(color: AppConstants.colorBlue),
                child: icon,
              ),
            );
          },
        ),
        const Spacer(),
      ],
    );
  }
}
