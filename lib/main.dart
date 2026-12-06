import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'screens/pin_login_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    sqfliteFfiInit();
  }
  runApp(const QuickTillApp());
}

class QuickTillApp extends StatelessWidget {
  const QuickTillApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'QuickTill',
      debugShowCheckedModeBanner: false,
      theme: QuickTillTheme.theme,
      home: const PinLoginScreen(),
    );
  }
}
