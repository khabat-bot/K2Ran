import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio/audio_service.dart';
import 'game/controls_config.dart';
import 'screens/home_screen.dart';
import 'services/save_repository.dart';
import 'ui/palette.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final prefs = await SharedPreferences.getInstance();
  final audio = AudioService.instance;
  await audio.init(prefs);
  await audio.startMusic();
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
        fontFamily: 'Silkscreen',
        scaffoldBackgroundColor: K2Palette.ink,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        visualDensity: VisualDensity.compact,
        colorScheme: const ColorScheme.dark(
          primary: K2Palette.vermilion,
          onPrimary: K2Palette.bone,
          secondary: K2Palette.ochre,
          onSecondary: K2Palette.ink,
          surface: K2Palette.ink2,
          onSurface: K2Palette.bone,
          error: K2Palette.vermilion,
          onError: K2Palette.bone,
        ),
        textTheme: const TextTheme(
          bodyMedium: TextStyle(color: K2Palette.bone),
          bodySmall: TextStyle(color: K2Palette.boneDim),
          titleLarge: TextStyle(color: K2Palette.bone, fontWeight: FontWeight.w700),
        ),
      ),
      home: HomeScreen(prefs: prefs, saves: saves, controls: controls),
    );
  }
}
