import 'package:flutter/material.dart';

import '../../theme/palette.dart';
import '../../widgets/voxel_sprite.dart';

/// Shown for the moment it takes to open the database and load content.
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Palette.lemonLit, Palette.cream],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              VoxelSprite(spriteKey: 'greeter_sol', height: 150),
              SizedBox(height: 20),
              Text(
                'Voxel Lingo',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: Palette.ink),
              ),
              SizedBox(height: 18),
              SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator(strokeWidth: 3, strokeCap: StrokeCap.round),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
