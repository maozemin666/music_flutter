import 'package:flutter/material.dart';
import 'package:music_downloader/logger.dart';

import 'constants.dart';
import 'music_list.dart';
import 'python_bridge.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _checkVersion();
  runApp(const MusicApp());
}

Future<void> _checkVersion() async {
  try {
    final version = await PythonBridge.getVersion();
    AppLogger.info('musicdl version: $version');
  } catch (e) {
    AppLogger.error('musicdl check failed: $e');
  }
}

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appTitle,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppConstants.seedColor,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: AppConstants.colorWhite,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppConstants.colorWhite,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: AppConstants.colorBlack87,
            fontSize: AppConstants.appBarFontSize,
            fontWeight: FontWeight.w600,
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppConstants.snackBarRadius),
          ),
        ),
      ),
      home: const MusicListPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}
