# 🎵 Music Downloader

Flutter 音乐搜索与下载工具，支持 QQ 音乐和网易云音乐。

<p align="center">
  <img src="assets/app_icon.png" width="100" alt="icon"/>
</p>


## ✨ 功能

- 🔍 **双源搜索** — QQ 音乐 + 网易云音乐，关键词和歌单链接
- 🎧 **在线播放** — 进度拖拽、上下首切歌、封面显示
- 🎤 **歌词同步** — LRC 解析，自动滚动，点击跳转播放
- 📥 **多音质下载** — 低/标准/高，单首和批量
- 🔀 **播放模式** — 顺序播放 / 单曲循环 / 随机播放
- ⚙️ **设置** — 音乐源、音质偏好、搜索数量、下载目录、搜索历史

## 🏗 技术栈

| 层 | 技术 |
|---|------|
| UI | Flutter / Dart |
| Python 运行时 | [Chaquopy](https://chaquo.com/chaquopy/) (Android) |
| 音乐引擎 | [musicdl](https://github.com/CharlesPikachu/musicdl) |
| 音频播放 | [just_audio](https://pub.dev/packages/just_audio) |
| 版本号 | [package_info_plus](https://pub.dev/packages/package_info_plus) |
| 存储 | [shared_preferences](https://pub.dev/packages/shared_preferences) |
| 文件选择 | [file_picker](https://pub.dev/packages/file_picker) |

## 🚀 运行

```
flutter pub get
flutter run
```

Android 需本地 Python 3.12，`android/gradle.properties` 配置 `chaquopy.buildPython`。

## 📂 项目结构

```
lib/
  main.dart               # 入口
  constants.dart          # 全局常量
  logger.dart             # 日志
  python_bridge.dart      # MethodChannel 桥接
  music_model.dart        # SongInfo 数据模型
  music_list.dart         # 搜索主页
  settings_page.dart      # 设置页
  player_page.dart        # 音乐播放器
android/app/src/main/
  python/music_helper.py  # 搜索/下载逻辑
  python/musicdl/         # 音乐引擎源码
  kotlin/.../MainActivity.kt  # Chaquopy 初始化 + MediaStore 写入
```

## 📄 协议

仅供学习交流。musicdl 引擎使用 [PolyForm-Noncommercial-1.0.0](https://polyformproject.org/licenses/noncommercial/1.0.0/)。

参考项目：

- [CharlesPikachu/musicdl](https://github.com/CharlesPikachu/musicdl) — Python 音乐引擎
- [MrsEWE44/musicDownload](https://github.com/MrsEWE44/musicDownload) — Flutter 移植版