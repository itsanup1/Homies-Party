import 'package:flutter/material.dart';

import '../../ui/app_palette.dart';

/// The 5 thematic biomes corresponding to each campaign level.
enum BounceThemeType {
  /// Level 1: Lush green hills and clear daylight sky.
  meadow,

  /// Level 2: Golden sunset heights with vibrant springboards and cloud silhouettes.
  heights,

  /// Level 3: Dark underground cavern with bioluminescent crystals and stalactites.
  cavern,

  /// Level 4: Ancient terracotta desert ruins with sandstone pillars and patrolling mechanisms.
  ruins,

  /// Level 5: Gothic midnight citadel with dark iron battlements and crimson bramble thorns.
  fortress,
}

/// Declarative visual styling configuration for a level's environment.
class BounceLevelTheme {
  final BounceThemeType type;
  final String name;
  final Color skyTop;
  final Color skyBottom;
  final Color distantHills;
  final Color midHills;
  final Color platformFill;
  final Color platformBorder;
  final Color platformTrim;
  final Color platformTrimAccent;
  final Color spikeColor;
  final Color spikeBorder;
  final Color hazardAccent;
  final Color dangerCueColor;

  const BounceLevelTheme({
    required this.type,
    required this.name,
    required this.skyTop,
    required this.skyBottom,
    required this.distantHills,
    required this.midHills,
    required this.platformFill,
    required this.platformBorder,
    required this.platformTrim,
    required this.platformTrimAccent,
    required this.spikeColor,
    required this.spikeBorder,
    required this.hazardAccent,
    required this.dangerCueColor,
  });

  /// Factory providing distinct, finely tuned visual identities for all 5 stages.
  static BounceLevelTheme forType(BounceThemeType type) {
    switch (type) {
      case BounceThemeType.meadow:
        return const BounceLevelTheme(
          type: BounceThemeType.meadow,
          name: 'Meadow & Nature',
          skyTop: Color(0xFF160E36),
          skyBottom: Color(0xFF331B69),
          distantHills: Color(0xFF14243B),
          midHills: Color(0xFF1B3D4A),
          platformFill: Color(0xFF281F4D),
          platformBorder: AppPalette.ink,
          platformTrim: Color(0xFF05FFA1), // Vibrant mint grass
          platformTrimAccent: Color(0xFF64FFDA),
          spikeColor: Color(0xFFEF4444),
          spikeBorder: AppPalette.ink,
          hazardAccent: AppPalette.confetti,
          dangerCueColor: Color(0xFFFF5252),
        );

      case BounceThemeType.heights:
        return const BounceLevelTheme(
          type: BounceThemeType.heights,
          name: 'Springboard Heights',
          skyTop: Color(0xFF2E1342),
          skyBottom: Color(0xFF6B2656),
          distantHills: Color(0xFF451952),
          midHills: Color(0xFF662549),
          platformFill: Color(0xFF3B1E45),
          platformBorder: AppPalette.ink,
          platformTrim: Color(0xFFFFD166), // Golden sunset crest
          platformTrimAccent: Color(0xFFFF9F1C),
          spikeColor: Color(0xFFFF4D6D),
          spikeBorder: AppPalette.ink,
          hazardAccent: Color(0xFFFF2A6D),
          dangerCueColor: Color(0xFFFF9F1C),
        );

      case BounceThemeType.cavern:
        return const BounceLevelTheme(
          type: BounceThemeType.cavern,
          name: 'Dark Spike Cavern',
          skyTop: Color(0xFF0A0717),
          skyBottom: Color(0xFF191230),
          distantHills: Color(0xFF130E26),
          midHills: Color(0xFF20173D),
          platformFill: Color(0xFF1C182B),
          platformBorder: AppPalette.ink,
          platformTrim: Color(0xFFBD68EE), // Luminescent purple crystal
          platformTrimAccent: Color(0xFFE0AAFF),
          spikeColor: Color(0xFFFF2E63),
          spikeBorder: Color(0xFF590925),
          hazardAccent: Color(0xFF08D9D6),
          dangerCueColor: Color(0xFFFF2E63),
        );

      case BounceThemeType.ruins:
        return const BounceLevelTheme(
          type: BounceThemeType.ruins,
          name: 'Ancient Hazard Ruins',
          skyTop: Color(0xFF1F101A),
          skyBottom: Color(0xFF422123),
          distantHills: Color(0xFF2E181F),
          midHills: Color(0xFF4A2528),
          platformFill: Color(0xFF382422),
          platformBorder: AppPalette.ink,
          platformTrim: Color(0xFFE2B714), // Weathered sandstone gold
          platformTrimAccent: Color(0xFFE76F51),
          spikeColor: Color(0xFFE63946),
          spikeBorder: AppPalette.ink,
          hazardAccent: Color(0xFFE76F51),
          dangerCueColor: Color(0xFFE63946),
        );

      case BounceThemeType.fortress:
        return const BounceLevelTheme(
          type: BounceThemeType.fortress,
          name: 'Citadel of Brambles',
          skyTop: Color(0xFF12030A),
          skyBottom: Color(0xFF2E0917),
          distantHills: Color(0xFF1F0611),
          midHills: Color(0xFF3B0B1E),
          platformFill: Color(0xFF1F131C),
          platformBorder: AppPalette.ink,
          platformTrim: Color(0xFFFF2A6D), // Menacing bramble thorn crimson
          platformTrimAccent: Color(0xFFFF758F),
          spikeColor: Color(0xFFFF0055),
          spikeBorder: Color(0xFF3A0012),
          hazardAccent: Color(0xFFFFB703),
          dangerCueColor: Color(0xFFFF0055),
        );
    }
  }
}

