import 'package:flutter/material.dart';

import '../../theme/palette.dart';
import '../../widgets/voxel_sprite.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Palette.lemon,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            VoxelSprite(spriteKey: 'greeter_sol', height: 150),
            SizedBox(height: 24),
            Text(
              'VOXEL LINGO',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w900,
                letterSpacing: 2,
                color: Palette.ink,
              ),
            ),
            SizedBox(height: 20),
            SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: Palette.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
