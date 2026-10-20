import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'features/auth/auth_screen.dart';
import 'features/map/country_map_screen.dart';
import 'features/onboarding/onboarding_flow.dart';
import 'features/shared/splash_screen.dart';
import 'services/service_locator.dart';
import 'state/session.dart';
import 'theme/app_theme.dart';

class VoxelLingoApp extends StatelessWidget {
  const VoxelLingoApp({super.key, required this.services});

  final Services services;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<Services>.value(value: services),
        ChangeNotifierProvider<Session>(
          create: (_) => Session(services)..restore(),
        ),
      ],
      child: MaterialApp(
        title: 'Voxel Lingo',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(),
        home: const _RootRouter(),
      ),
    );
  }
}

/// Decides the landing screen from session state.
///
/// Deliberately a widget rather than a route table: the "where should the user
/// be" question depends only on the session, and expressing it as one switch
/// is easier to follow than a set of redirect guards. Everything past the
/// landing screen is a normal `Navigator.push`.
class _RootRouter extends StatelessWidget {
  const _RootRouter();

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();

    if (session.isLoading) return const SplashScreen();
    if (!session.isSignedIn) return const AuthScreen();

    final profile = session.requireProfile;

    // Onboarding covers language choice, the placement exam and the beginner
    // intro conversation. It runs until both flags are set.
    if (!profile.placementTaken || !profile.introCompleted) {
      return const OnboardingFlow();
    }

    return const CountryMapScreen();
  }
}
