import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import 'ui/home_shell.dart';

class LocalChatArchiveApp extends StatelessWidget {
  const LocalChatArchiveApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '本地聊记',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const HomeShell(),
    );
  }
}
