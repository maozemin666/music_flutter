import 'package:flutter/material.dart';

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
    debugPrint('musicdl version: $version');
  } catch (e) {
    debugPrint('musicdl check failed: $e');
  }
}

class MusicApp extends StatelessWidget {
  const MusicApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '音乐下载器',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: Colors.white,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: Colors.black87,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
      home: const MusicListPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}
