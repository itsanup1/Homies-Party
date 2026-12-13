import 'package:flutter/material.dart';

/// Thematic tags retained for level metadata compatibility.
/// All levels share one unified 2D cartoon jungle-platformer visual identity.
enum BounceThemeType {
  meadow,
  heights,
  cavern,
  ruins,
  fortress,
}

/// Unified 2D cartoon platformer visual styling shared across all 20 levels.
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

  /// Unified Ancient Jungle-Temple palette matching the two reference images.
  static const BounceLevelTheme _unified = BounceLevelTheme(
    type: BounceThemeType.meadow,
    name: 'Ancient Jungle Temple',
    skyTop: Color(0xFF34BEFF),
    skyBottom: Color(0xFFA8ECFF),
    distantHills: Color(0xFFC5F3FF),
    midHills: Color(0xFF47BC3B),
    platformFill: Color(0xFFA88958), // Carved sandstone brick
    platformBorder: Color(0xFF1F1810), // Crisp dark cartoon ink
    platformTrim: Color(0xFF4CD93B), // Jungle moss/grass
    platformTrimAccent: Color(0xFFE5CE9E),
    spikeColor: Color(0xFFCBB07E),
    spikeBorder: Color(0xFF1F1810),
    hazardAccent: Color(0xFFFFCA28),
    dangerCueColor: Color(0xFFFF5252),
  );

  static BounceLevelTheme forType(BounceThemeType type) {
    return BounceLevelTheme(
      type: type,
      name: _unified.name,
      skyTop: _unified.skyTop,
      skyBottom: _unified.skyBottom,
      distantHills: _unified.distantHills,
      midHills: _unified.midHills,
      platformFill: _unified.platformFill,
      platformBorder: _unified.platformBorder,
      platformTrim: _unified.platformTrim,
      platformTrimAccent: _unified.platformTrimAccent,
      spikeColor: _unified.spikeColor,
      spikeBorder: _unified.spikeBorder,
      hazardAccent: _unified.hazardAccent,
      dangerCueColor: _unified.dangerCueColor,
    );
  }
}
