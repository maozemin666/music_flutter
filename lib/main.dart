import 'package:flutter/material.dart';
import 'package:serious_python/serious_python.dart';

import 'constants.dart';
import 'logger.dart';
import 'music_list.dart';
import 'python_bridge.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initPython();
  runApp(const MusicApp());
}

Future<void> _initPython() async {
  try {
    // Initialize the file-based IPC bridge first
    final dataDir = await PythonBridge.initialize();

    // Start the Python runtime in background, passing the IPC data dir
    SeriousPython.run(
      appFileName: 'main.py',
      environmentVariables: {
        'PYTHONUNBUFFERED': '1',
        'MUSIC_DL_DATA_DIR': dataDir,
      },
    );

    // Give Python a moment to start
    AppLogger.info('Waiting for Python startup...');
    await Future.delayed(const Duration(milliseconds: 500));

    // Verify connectivity
    final version = await PythonBridge.getVersion();
    AppLogger.info('musicdl version: $version');
  } catch (e) {
    AppLogger.error('Python init failed: $e');
    // App can still run — search/download will show errors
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
