import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'theme/tokyo_night.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock editor shell to portrait mode for one-handed mobile workflow.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: TokyoNightColors.bgDark,
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  runApp(const PluseStudioApp());
}
