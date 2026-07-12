import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'python_bridge.dart';

/// 设置页面：音乐源选择 + 搜索数量配置 + 下载目录
class SettingsPage extends StatefulWidget {
  final Set<String> selectedSources;
  final int searchSize;
  final String audioQuality;

  const SettingsPage({
    super.key,
    required this.selectedSources,
    required this.searchSize,
    required this.audioQuality,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const _prefsKeySources = 'selected_sources';
  static const _prefsKeySize = 'search_size';
  static const _prefsKeyDir = 'download_dir';
  static const _prefsKeyQuality = 'audio_quality';

  static const _allSources = ['QQ音乐', '网易云音乐'];

  late Set<String> _selectedSources;
  late int _searchSize;
  String _audioQuality = 'standard';
  String _downloadDir = '';
  final _dirController = TextEditingController();
  bool _loadingDir = true;

  @override
  void initState() {
    super.initState();
    _selectedSources = Set.from(widget.selectedSources);
    _searchSize = widget.searchSize;
    _audioQuality = widget.audioQuality;
    _loadDownloadDir();
  }

  Future<void> _loadDownloadDir() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefsKeyDir);
    try {
      final current = saved ?? await PythonBridge.getDownloadDir();
      if (mounted) {
        setState(() {
          _downloadDir = current;
          _dirController.text = current;
          _loadingDir = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _downloadDir = saved ?? '';
          _dirController.text = _downloadDir;
          _loadingDir = false;
        });
      }
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKeySources, _selectedSources.toList());
    await prefs.setInt(_prefsKeySize, _searchSize);
    await prefs.setString(_prefsKeyDir, _downloadDir);
    await prefs.setString(_prefsKeyQuality, _audioQuality);
  }

  Future<void> _changeDownloadDir() async {
    final newDir = _dirController.text.trim();
    if (newDir.isEmpty || newDir == _downloadDir) return;

    // 请求存储权限
    var status = await Permission.storage.status;
    if (!status.isGranted) {
      status = await Permission.storage.request();
    }
    if (!status.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('需要存储权限才能更改下载目录')),
        );
      }
      return;
    }

    try {
      await PythonBridge.setDownloadDir(newDir);
      setState(() => _downloadDir = newDir);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('下载目录已更新'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      _dirController.text = _downloadDir;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('设置失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  void dispose() {
    _dirController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 音乐源选择
          _buildSection(
            title: '音乐源',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '选择启用的音乐源（至少选一个）',
                  style: TextStyle(fontSize: 13, color: Colors.grey),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _allSources.map((source) {
                      final isSelected = _selectedSources.contains(source);
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(source),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _selectedSources.add(source);
                              } else {
                                if (_selectedSources.length > 1) {
                                  _selectedSources.remove(source);
                                }
                              }
                            });
                          },
                          selectedColor: Colors.blue.shade100,
                          backgroundColor: Colors.grey.shade200,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? Colors.blue.shade900
                                : Colors.black87,
                          ),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 音质偏好
          _buildSection(
            title: '音质偏好',
            child: Row(
              children: [
                const Text('下载音质', style: TextStyle(fontSize: 15)),
                const Spacer(),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _audioQuality,
                    isDense: true,
                    style: const TextStyle(
                      fontSize: 15,
                      color: Colors.black87,
                      fontWeight: FontWeight.w500,
                    ),
                    items: const [
                      DropdownMenuItem(value: 'lowest', child: Text('低音质')),
                      DropdownMenuItem(value: 'standard', child: Text('标准音质')),
                      DropdownMenuItem(value: 'high', child: Text('高音质')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _audioQuality = v);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 搜索数量
          _buildSection(
            title: '搜索数量',
            child: Row(
              children: [
                const Text('每源显示', style: TextStyle(fontSize: 15)),
                const Spacer(),
                DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _searchSize,
                    isDense: true,
                    style: const TextStyle(
                      fontSize: 15,
                      color: Colors.black87,
                      fontWeight: FontWeight.w500,
                    ),
                    items: const [
                      DropdownMenuItem(value: 5, child: Text('5 条')),
                      DropdownMenuItem(value: 10, child: Text('10 条')),
                      DropdownMenuItem(value: 15, child: Text('15 条')),
                      DropdownMenuItem(value: 20, child: Text('20 条')),
                      DropdownMenuItem(value: 50, child: Text('50 条')),
                      DropdownMenuItem(value: 100, child: Text('100 条')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _searchSize = v);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // 下载目录
          _buildSection(
            title: '下载目录',
            child: _loadingDir
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _dirController,
                              style: const TextStyle(fontSize: 14),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                hintText: '输入下载目录路径',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: _changeDownloadDir,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                            ),
                            child: const Text('应用'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '当前: $_downloadDir',
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ElevatedButton(
            onPressed: () {
              _save();
              Navigator.of(context).pop({
                'sources': _selectedSources,
                'searchSize': _searchSize,
                'audioQuality': _audioQuality,
              });
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('保存', style: TextStyle(fontSize: 16)),
          ),
        ),
      ),
    );
  }

  Widget _buildSection({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
