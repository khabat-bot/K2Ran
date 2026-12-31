import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'game/controls_config.dart';
import 'screens/home_screen.dart';
import 'services/save_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final prefs = await SharedPreferences.getInstance();
  final saves = SaveRepository(prefs);
  final controls = ControlsConfig.loadFrom(prefs);
  runApp(K2RanApp(prefs: prefs, saves: saves, controls: controls));
}

class K2RanApp extends StatelessWidget {
  const K2RanApp({
    super.key,
    required this.prefs,
    required this.saves,
    required this.controls,
  });

  final SharedPreferences prefs;
  final SaveRepository saves;
  final ControlsConfig controls;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'K2Ran',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4DE1FF),
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: const Color(0xFF070B18),
      ),
      home: HomeScreen(prefs: prefs, saves: saves, controls: controls),
    );
  }
}
