import 'package:flutter/material.dart';
import '../battleship/battleship_mode_select_screen.dart';
import '../bounce/ui/bounce_game_screen.dart';
import '../bowling/ui/bowling_mode_select_screen.dart';
import '../carrom/carrom_mode_select_screen.dart';
import '../connect4/connect4_mode_select_screen.dart';
import '../cornhole/ui/cornhole_mode_select_screen.dart';
import '../dots_and_boxes/dots_and_boxes_screen.dart';
import '../pen_fight/pen_fight_mode_select_screen.dart';
import '../screens/ludo_mode_select_screen.dart';
import '../snl/snl_mode_select_screen.dart';
import '../stack/stack_game_screen.dart';
import '../tug_of_war/tug_of_war_screen.dart';
import '../ui/app_palette.dart';
import '../would_you_rather/wyr_setup_screen.dart';

enum GameCategory { board, party }

/// One entry in the game catalogue. To add a game: append a [GameInfo] to
/// [GameCatalog.all] with its launch screen builder. Nothing else changes.
class GameInfo {
  final String id;
  final String title;
  final String emoji;
  final String badge;
  final String subtitle;
  final GameCategory category;
  final int minPlayers;
  final int maxPlayers;
  final bool hasComputerMode;

  /// Short rules shown on the details screen, one line each.
  final List<String> rules;

  /// Rough length of one game, e.g. '10-20 min' (an estimate, not a promise).
  final String duration;
  final Color accent;
  final List<Color> gradient;
  final Color glow;

  /// Small card art under assets/, or null to show [emoji] on the game colour.
  final String? art;

  /// Builds the game's existing entry screen (mode select or game screen).
  final Widget Function() launch;

  const GameInfo({
    required this.id,
    required this.title,
    required this.emoji,
    required this.badge,
    required this.subtitle,
    required this.category,
    required this.minPlayers,
    required this.maxPlayers,
    required this.hasComputerMode,
    required this.rules,
    required this.duration,
    required this.accent,
    required this.gradient,
    required this.glow,
    required this.launch,
    this.art,
  });
}

/// Single source of truth for the games shown in the app. All entries are
/// local (pass-and-play / vs computer); none supports online play yet.
class GameCatalog {
  GameCatalog._();

  static final List<GameInfo> all = [
    GameInfo(
      id: 'ludo',
      title: 'Ludo',
      emoji: '♟️',
      badge: 'STRATEGY',
      subtitle: '2–4 players · 4 tokens each\nRace all tokens home',
      category: GameCategory.board,
      minPlayers: 2,
      maxPlayers: 4,
      hasComputerMode: true,
      accent: AppPalette.ludo,
      gradient: AppPalette.ludoGradient,
      glow: AppPalette.ludoGlow,
      rules: [
        'Roll a six to bring a token out of your base.',
        'Move a token clockwise by the number you roll.',
        'Landing on an opponent sends their token back to base.',
        'Get all four of your tokens home first to win.',
      ],
      duration: '10-30 min',
      launch: () => const LudoModeSelectScreen(),
      art: 'assets/images/small/ludo.webp',
    ),
    GameInfo(
      id: 'snl',
      title: 'Snakes & Ladders',
      emoji: '🐍',
      badge: 'CLASSIC',
      subtitle: '2–4 players · 1 token each\nBe first to reach 100',
      category: GameCategory.board,
      minPlayers: 2,
      maxPlayers: 4,
      hasComputerMode: true,
      accent: AppPalette.snl,
      gradient: AppPalette.snlGradient,
      glow: AppPalette.snlGlow,
      rules: [
        'Take turns rolling the dice and moving your token.',
        'Ladders lift you up. Snakes slide you down.',
        'You need the exact roll to land on 100.',
        'First to reach 100 wins.',
      ],
      duration: '5-15 min',
      launch: () => const SnlModeSelectScreen(),
      art: 'assets/images/small/snakes.webp',
    ),
    GameInfo(
      id: 'carrom',
      title: 'Carrom',
      emoji: '🎯',
      badge: 'PHYSICS',
      subtitle: '2 players · 9 coins each + Queen\nPocket & cover Queen to win',
      category: GameCategory.board,
      minPlayers: 2,
      maxPlayers: 2,
      hasComputerMode: true,
      accent: AppPalette.carrom,
      gradient: AppPalette.carromGradient,
      glow: AppPalette.carromGlow,
      rules: [
        'Flick the striker to pocket your coins.',
        'Pocket the Queen, then cover it with one of your own coins.',
        'Clear all your coins to win.',
      ],
      duration: '10-20 min',
      launch: () => const CarromModeSelectScreen(),
      art: 'assets/images/small/carrom.webp',
    ),
    GameInfo(
      id: 'battleship',
      title: 'Battleship',
      emoji: '🚢',
      badge: 'RADAR DUEL',
      subtitle: '2 players · 4 ships each\nLocate and sink enemy fleet',
      category: GameCategory.board,
      minPlayers: 2,
      maxPlayers: 2,
      hasComputerMode: true,
      accent: AppPalette.battleship,
      gradient: AppPalette.battleshipGradient,
      glow: AppPalette.battleshipGlow,
      rules: [
        'Place your four ships on the grid in secret.',
        'Take turns guessing a square on your opponent\'s grid.',
        'A hit lets you know a ship is there. Sink every ship to win.',
      ],
      duration: '10-15 min',
      launch: () => const BattleshipModeSelectScreen(),
      art: 'assets/images/small/battleship.webp',
    ),
    GameInfo(
      id: 'pen_fight',
      title: 'Pen Fight',
      emoji: '🖊️',
      badge: 'TABLETOP',
      subtitle: '2 players · Best of 3 rounds\nAim, flick & knock opponent off',
      category: GameCategory.board,
      minPlayers: 2,
      maxPlayers: 2,
      hasComputerMode: true,
      accent: AppPalette.candy,
      gradient: [Color(0xFF8E3BFF), AppPalette.candy],
      glow: Color(0x40FF5C8A),
      rules: [
        'Aim and flick your pen to knock the other pen off the table.',
        'Best of three rounds wins.',
      ],
      duration: '3-5 min',
      launch: () => const PenFightModeSelectScreen(),
    ),
    GameInfo(
      id: 'connect4',
      title: 'Connect Four',
      emoji: '🔴',
      badge: 'STRATEGY',
      subtitle: '2 players, line up four discs',
      category: GameCategory.board,
      minPlayers: 2,
      maxPlayers: 2,
      hasComputerMode: true,
      accent: AppPalette.sky,
      gradient: [Color(0xFF6D5BFF), AppPalette.sky],
      glow: Color(0x403DB8FF),
      rules: [
        'Take turns dropping a disc into a column.',
        'The first player to line up four in a row wins.',
        'Lines can run across, up and down, or diagonally.',
      ],
      duration: '3-8 min',
      launch: () => const ConnectFourModeSelectScreen(),
    ),
    GameInfo(
      id: 'wyr',
      title: 'Would You Rather',
      emoji: '🤔',
      badge: 'PARTY',
      subtitle: '2-8 players, one phone, secret votes',
      category: GameCategory.party,
      minPlayers: 2,
      maxPlayers: 8,
      hasComputerMode: false,
      accent: AppPalette.candy,
      gradient: [AppPalette.candy, Color(0xFFFFB400)],
      glow: Color(0x40FF5C8A),
      rules: [
        'Pass one phone around the group.',
        'Everyone votes in secret on a would-you-rather question.',
        'Then see how the group voted.',
      ],
      duration: '5-20 min',
      launch: () => const WyrSetupScreen(),
    ),
    GameInfo(
      id: 'bounce',
      title: 'Roll Quest',
      emoji: '🔴',
      badge: 'PLATFORMER',
      subtitle: '1 player · 20 levels\nRoll, leap & solve physics trials',
      category: GameCategory.board,
      minPlayers: 1,
      maxPlayers: 1,
      hasComputerMode: false,
      accent: AppPalette.candy,
      gradient: [Color(0xFFE51C23), AppPalette.candy],
      glow: Color(0x40FF5252),
      rules: [
        'Roll and jump across platforms, slopes, and chasms.',
        'Avoid deadly spikes, abyss pits, and patrolling hazards.',
        'Trigger checkpoints to save your progress.',
        'Collect crystal relics and reach the Gateway to win.',
      ],
      duration: '3-8 min',
      launch: () => const BounceGameScreen(initialLevel: 1),
    ),
    GameInfo(
      id: 'cornhole',
      title: 'Cornhole',
      emoji: '🎯',
      badge: 'TOSS & SCORE',
      subtitle: '2 players · Pass & Play or vs CPU\nAim, toss & sink bags',
      category: GameCategory.board,
      minPlayers: 2,
      maxPlayers: 2,
      hasComputerMode: true,
      accent: AppPalette.confetti,
      gradient: [Color(0xFFE53935), Color(0xFFFFB400)],
      glow: Color(0x40E53935),
      rules: [
        'Toss beanbags toward the inclined cornhole board.',
        'Score 3 points in the hole, 1 point on the board.',
        'Cancellation scoring: only the round difference counts.',
        'First to 21 points wins (or highest score after 8 rounds).',
      ],
      duration: '5-10 min',
      launch: () => const CornholeModeSelectScreen(),
    ),
    GameInfo(
      id: 'bowling',
      title: 'Ten-Pin Bowling',
      emoji: '🎳',
      badge: 'STRIKE & SPARE',
      subtitle: '2 players · Pass & Play or vs CPU\nSwipe to roll & hook for strikes',
      category: GameCategory.board,
      minPlayers: 2,
      maxPlayers: 2,
      hasComputerMode: true,
      accent: const Color(0xFF2563EB),
      gradient: const [Color(0xFF1E3A8A), Color(0xFF3B82F6)],
      glow: const Color(0x403B82F6),
      rules: [
        'Swipe to roll: swipe direction sets aim, speed sets power.',
        'Curve horizontally on release to add hook spin.',
        'Knock down all 10 pins in each frame (up to 2 rolls).',
        'Strike = 10 + next 2 rolls; Spare = 10 + next 1 roll.',
        '4 frames total; bonus rolls awarded in Frame 4!',
      ],
      duration: '5-8 min',
      launch: () => const BowlingModeSelectScreen(),
    ),
    GameInfo(
      id: 'stack',
      title: 'Crane Tower Rush',
      emoji: '🏗️',
      badge: 'ARCADE',
      subtitle: '1 player · Crane timing\nDrop shipping containers sky-high',
      category: GameCategory.board,
      minPlayers: 1,
      maxPlayers: 1,
      hasComputerMode: false,
      accent: const Color(0xFFF59E0B),
      gradient: const [Color(0xFFB45309), Color(0xFF0284C7)],
      glow: const Color(0x40F59E0B),
      rules: [
        'Tap anywhere to release the shipping container from the crane hook.',
        'Overhanging edges are sliced off and tumble away.',
        'Land squarely for Perfect drops and escalating combo multipliers.',
        'Missing the tower completely ends your shift.',
      ],
      duration: '1-5 min',
      launch: () => const StackGameScreen(),
    ),
    GameInfo(
      id: 'dots_and_boxes',
      title: 'Dots & Boxes',
      emoji: '🔲',
      badge: 'CLASSIC',
      subtitle: '2 players · Pass & play\nClaim boxes for extra turns',
      category: GameCategory.board,
      minPlayers: 2,
      maxPlayers: 2,
      hasComputerMode: false,
      accent: AppPalette.candy,
      gradient: const [Color(0xFFFF5C8A), Color(0xFFFFB400)],
      glow: const Color(0x40FF5C8A),
      rules: [
        'Take turns tapping between two adjacent dots to draw a line.',
        'Completing the fourth side of a square claims that box.',
        'Claiming a box gives you another turn immediately.',
        'The player with the most boxes when the grid fills wins.',
      ],
      duration: '3-6 min',
      launch: () => const DotsAndBoxesScreen(),
    ),
    GameInfo(
      id: 'tug_of_war',
      title: 'Tap Tug-of-War',
      emoji: '🪢',
      badge: 'PARTY DUEL',
      subtitle: '2 players · Simultaneous taps\nPull the rope to your side',
      category: GameCategory.party,
      minPlayers: 2,
      maxPlayers: 2,
      hasComputerMode: false,
      accent: AppPalette.confetti,
      gradient: const [Color(0xFFFFB400), Color(0xFFFF5C8A)],
      glow: const Color(0x40FFB400),
      rules: [
        'Face each other with one phone between you.',
        'Wait for the 3-2-1 countdown, then tap your side as fast as you can.',
        'First player to pull the center marker to their goal wins!',
      ],
      duration: '1-2 min',
      launch: () => const TugOfWarScreen(),
    ),
  ];

  static List<GameInfo> byCategory(GameCategory c) =>
      all.where((g) => g.category == c).toList();
}
