import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'features/dashboard/dashboard_screen.dart';

class TaskMindApp extends StatelessWidget {
  const TaskMindApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'TaskMind', debugShowCheckedModeBanner: false,
        theme: AppTheme.light, darkTheme: AppTheme.dark, themeMode: ThemeMode.system,
        home: const DashboardScreen());
}
