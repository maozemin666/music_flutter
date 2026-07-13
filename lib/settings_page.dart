import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'constants.dart';
import 'python_bridge.dart';
import 'logger.dart';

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
  static const _qualityItems = [
    DropdownMenuItem(
      value: AppConstants.qualityLowest,
      child: Text(AppConstants.labelLowQuality),
    ),
    DropdownMenuItem(
      value: AppConstants.qualityStandard,
      child: Text(AppConstants.labelStandardQuality),
    ),
    DropdownMenuItem(
      value: AppConstants.qualityHigh,
      child: Text(AppConstants.labelHighQuality),
    ),
  ];

  late Set<String> _selectedSources;
  late int _searchSize;
  String _audioQuality = AppConstants.qualityStandard;
  String _downloadDir = '';
  bool _loadingDir = true;
  String _dlVersion = '';
  String _appVersion = '';

  @override
  void initState() {
    super.initState();
    _selectedSources = Set.from(widget.selectedSources);
    _searchSize = widget.searchSize;
    _audioQuality = widget.audioQuality;
    _loadDownloadDir();
    _loadVersion();
    _loadAppVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final v = await PythonBridge.getVersion();
      if (mounted) setState(() => _dlVersion = v);
    } catch (_) {}
  }

  Future<void> _loadAppVersion() async {
    try {
      final v = await PythonBridge.getAppVersion();
      if (mounted) setState(() => _appVersion = v);
    } catch (_) {}
  }

  Future<void> _loadDownloadDir() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(AppConstants.prefsKeyDir);
    try {
      final current = saved ?? await PythonBridge.getDownloadDir();
      if (mounted) {
        setState(() {
          _downloadDir = current;
          _loadingDir = false;
        });
      }
    } catch (_) {
      AppLogger.error(AppConstants.logLoadDirFailed);
      if (mounted) {
        setState(() {
          _downloadDir = saved ?? '';
          _loadingDir = false;
        });
      }
    }
  }

  Future<void> _saveSources() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      AppConstants.prefsKeySources,
      _selectedSources.toList(),
    );
  }

  Future<void> _saveSize(int v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(AppConstants.prefsKeySize, v);
  }

  Future<void> _saveQuality(String v) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefsKeyQuality, v);
  }

  Future<void> _browseDownloadDir() async {
    final result = await FilePicker.platform.getDirectoryPath();
    if (result == null || result == _downloadDir) return;

    try {
      await PythonBridge.setDownloadDir(result);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.prefsKeyDir, result);
      setState(() => _downloadDir = result);
    } on PythonBridgeException catch (e) {
      AppLogger.error(AppConstants.logSetDirFailed, e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppConstants.settingsFailed(e.message)),
            backgroundColor: AppConstants.colorRed,
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.labelSettings),
        backgroundColor: AppConstants.colorWhite,
        surfaceTintColor: AppConstants.colorWhite,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppConstants.paddingPage),
        children: [
          _buildSection(
            title: AppConstants.sectionMusicSource,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  AppConstants.hintSourceSelect,
                  style: AppConstants.textHint,
                ),
                const SizedBox(height: AppConstants.spacingL),
                SizedBox(
                  height: AppConstants.chipHeight,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: AppConstants.allSources.map((source) {
                      final isSelected = _selectedSources.contains(source);
                      return Padding(
                        padding: const EdgeInsets.only(
                          right: AppConstants.spacingM,
                        ),
                        child: ChoiceChip(
                          label: Text(source),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() {
                              if (selected) {
                                _selectedSources.add(source);
                              } else if (_selectedSources.length > 1) {
                                _selectedSources.remove(source);
                              }
                            });
                            _saveSources();
                          },
                          selectedColor: AppConstants.colorBlue100,
                          backgroundColor: AppConstants.colorGrey200,
                          labelStyle: TextStyle(
                            color: isSelected
                                ? AppConstants.colorBlue900
                                : AppConstants.colorBlack87,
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
          const SizedBox(height: AppConstants.spacingSection),
          _buildSection(
            title: AppConstants.sectionQuality,
            child: Row(
              children: [
                const Text(
                  AppConstants.labelDownloadQuality,
                  style: AppConstants.textLabel,
                ),
                const Spacer(),
                DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _audioQuality,
                    isDense: true,
                    style: AppConstants.textDropdown,
                    items: _qualityItems,
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _audioQuality = v);
                        _saveQuality(v);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingSection),
          _buildSection(
            title: AppConstants.sectionSearchSize,
            child: Row(
              children: [
                const Text(
                  AppConstants.labelPerSource,
                  style: AppConstants.textLabel,
                ),
                const Spacer(),
                DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _searchSize,
                    isDense: true,
                    style: AppConstants.textDropdown,
                    items: AppConstants.searchSizeOptions
                        .map(
                          (n) => DropdownMenuItem(
                            value: n,
                            child: Text(AppConstants.sizeOption(n)),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _searchSize = v);
                        _saveSize(v);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppConstants.spacingSection),
          _buildSection(
            title: AppConstants.sectionDownloadDir,
            child: _loadingDir
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _downloadDir,
                        style: AppConstants.textHint,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppConstants.spacingM),
                      ElevatedButton.icon(
                        onPressed: _browseDownloadDir,
                        icon: const Icon(
                          Icons.folder_open,
                          size: AppConstants.iconSizeNormal,
                        ),
                        label: const Text(AppConstants.labelBrowse),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppConstants.colorBlue,
                          foregroundColor: AppConstants.colorWhite,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppConstants.spacingXXL,
                            vertical: AppConstants.spacingL,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: AppConstants.spacingSection),
          Center(
            child: Text(
              'v$_appVersion  |  Supported by musicdl v$_dlVersion',
              style: AppConstants.textHint,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(AppConstants.paddingCard),
      decoration: BoxDecoration(
        color: AppConstants.colorGrey50,
        borderRadius: BorderRadius.circular(AppConstants.radiusCard),
        border: Border.all(color: AppConstants.colorGrey200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppConstants.textSectionTitle),
          const SizedBox(height: AppConstants.spacingXL),
          child,
        ],
      ),
    );
  }
}
