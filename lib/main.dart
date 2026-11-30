import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'particle_tree.dart';
import 'seasonal_app_icon_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const ParticleTreeApp());
}

class ParticleTreeApp extends StatefulWidget {
  const ParticleTreeApp({super.key});

  @override
  State<ParticleTreeApp> createState() => _ParticleTreeAppState();
}

class _ParticleTreeAppState extends State<ParticleTreeApp> {
  late final SeasonalAppIconController _identity;

  @override
  void initState() {
    super.initState();
    _identity = SeasonalAppIconController()..start();
  }

  @override
  void dispose() {
    _identity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const preview = String.fromEnvironment('CHRISTMAS_PREVIEW_DATE');
    final previewDate = kDebugMode ? DateTime.tryParse(preview) : null;

    return AnimatedBuilder(
      animation: _identity,
      builder: (context, child) => MaterialApp(
        title: _identity.identity.label,
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xff050b12),
          useMaterial3: true,
        ),
        home: ParticleTreePage(previewDate: previewDate),
      ),
    );
  }
}
