import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'features/audio_player/audio_handler/sungs_spot_audio_handler.dart';
import 'injection_container.dart';
import 'splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Force portrait orientation
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Dark system UI overlays
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor:            Colors.transparent,
      statusBarIconBrightness:   Brightness.light,
      systemNavigationBarColor:  Color(0xFF0A0A0A),
    ),
  );

  // Initialise audio_service background task BEFORE runApp
  final audioHandler = await initAudioService();

  // Wire up service locator
  configureDependencies(audioHandler);

  runApp(
    const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SplashScreen(),
    ),
  );
}
             
