import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'screens/loading_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // The loading screen may be shown in either orientation, so we do NOT lock
  // orientation here. The game itself locks to portrait when it starts.
  runApp(const RoosterSprintApp());
}

class RoosterSprintApp extends StatelessWidget {
  const RoosterSprintApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rooster Sprint',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.night,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.deepGold,
          brightness: Brightness.dark,
        ),
      ),
      home: const LoadingScreen(),
    );
  }
}