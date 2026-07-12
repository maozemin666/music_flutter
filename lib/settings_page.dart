import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 设置页面：音乐源选择 + 搜索数量配置
class SettingsPage extends StatefulWidget {
  final Set<String> selectedSources;
  final int searchSize;

  const SettingsPage({
    super.key,
    required this.selectedSources,
    required this.searchSize,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static const _prefsKey = 'selected_sources';
  static const _prefsKeySize = 'search_size';

  static const _allSources = ['QQ音乐', '网易云音乐'];

  late Set<String> _selectedSources;
  late int _searchSize;

  @override
  void initState() {
    super.initState();
    _selectedSources = Set.from(widget.selectedSources);
    _searchSize = widget.searchSize;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, _selectedSources.toList());
    await prefs.setInt(_prefsKeySize, _searchSize);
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
          // 搜索数量
          _buildSection(
            title: '搜索数量',
            child: Row(
              children: [
                const Text(
                  '每源显示',
                  style: TextStyle(fontSize: 15),
                ),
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
