import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'splash_screen.dart';
import 'storage.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: PB.bg1,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  await Storage.init();
  runApp(const PrismBreakApp());
}

class PrismBreakApp extends StatelessWidget {
  const PrismBreakApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Prism Break',
      debugShowCheckedModeBanner: false,
      theme: PB.theme(),
      home: const SplashScreen(),
      builder: (context, child) => MediaQuery.withNoTextScaling(child: child!),
    );
  }
}
