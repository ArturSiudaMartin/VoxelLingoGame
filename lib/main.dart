import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'art/art_registry.dart';
import 'art/avatar_art.dart';
import 'services/service_locator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Portrait only: every screen is designed for a phone held upright, and the
  // conversation view in particular assumes a tall avatar area.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final services = await Services.boot();
  await ArtRegistry.load();
  await AvatarArt.load();

  runApp(VoxelLingoApp(services: services));
}
