import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cornhole_config.dart';

/// Player teams in Cornhole.
enum CornholePlayer {
  red,
  blue;

  String get displayName => this == CornholePlayer.red ? 'Player 1' : 'Player 2';
  String get shortName => this == CornholePlayer.red ? 'Red' : 'Blue';

  Color get color => this == CornholePlayer.red
      ? const Color(0xFFE53935)
      : const Color(0xFF1E88E5);

  Color get darkColor => this == CornholePlayer.red
      ? const Color(0xFFB71C1C)
      : const Color(0xFF0D47A1);

  Color get lightColor => this == CornholePlayer.red
      ? const Color(0xFFFF8A80)
      : const Color(0xFF90CAF9);

  CornholePlayer get opponent =>
      this == CornholePlayer.red ? CornholePlayer.blue : CornholePlayer.red;
}

/// Mode of the Cornhole game.
enum CornholeGameMode {
  passAndPlay,
  vsComputer;

  String get title => this == CornholeGameMode.passAndPlay
      ? 'Play with a Friend'
      : 'Play the Computer';

  String get subtitle => this == CornholeGameMode.passAndPlay
      ? 'Pass & play on one phone'
      : 'Challenge the fair Cornhole AI';
}

/// Physics lifecycle state of an individual bag.
enum BagStatus {
  inHand,
  flying,
  sliding,
  onBoard,
  inHole,
  offBoard;

  bool get isSettled =>
      this == BagStatus.onBoard ||
      this == BagStatus.inHole ||
      this == BagStatus.offBoard;

  bool get isActiveInAirOrSlide =>
      this == BagStatus.flying || this == BagStatus.sliding;
}

/// Lightweight 3D vector for deterministic 3D physics calculations.
class Vector3 {
  final double x;
  final double y;
  final double z;

  const Vector3(this.x, this.y, this.z);

  static const Vector3 zero = Vector3(0, 0, 0);

  Vector3 operator +(Vector3 other) =>
      Vector3(x + other.x, y + other.y, z + other.z);

  Vector3 operator -(Vector3 other) =>
      Vector3(x - other.x, y - other.y, z - other.z);

  Vector3 operator *(double scalar) =>
      Vector3(x * scalar, y * scalar, z * scalar);

  Vector3 operator /(double scalar) =>
      Vector3(x / scalar, y / scalar, z / scalar);

  double dot(Vector3 other) => x * other.x + y * other.y + z * other.z;

  double get lengthSquared => x * x + y * y + z * z;
  double get length => math.sqrt(lengthSquared);

  Vector3 get normalized {
    final len = length;
    return len > 0.00001 ? this / len : Vector3.zero;
  }

  double distanceTo(Vector3 other) => (this - other).length;

  Vector3 copyWith({double? x, double? y, double? z}) =>
      Vector3(x ?? this.x, y ?? this.y, z ?? this.z);

  @override
  String toString() =>
      'Vector3(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)}, ${z.toStringAsFixed(1)})';
}

/// A single Cornhole bag in the match.
class CornholeBag {
  final int id;
  final CornholePlayer owner;
  Vector3 position;
  Vector3 velocity;
  BagStatus status;
  double rotation; // Radians around Z
  double angularVelocity;
  bool isAirmail;
  int fallIntoHoleStep;

  CornholeBag({
    required this.id,
    required this.owner,
    required this.position,
    this.velocity = Vector3.zero,
    this.status = BagStatus.inHand,
    this.rotation = 0.0,
    this.angularVelocity = 0.0,
    this.isAirmail = false,
    this.fallIntoHoleStep = 0,
  });

  int get scoreValue {
    switch (status) {
      case BagStatus.inHole:
        return CornholeConfig.pointsInHole;
      case BagStatus.onBoard:
        return CornholeConfig.pointsOnBoard;
      case BagStatus.offBoard:
      case BagStatus.flying:
      case BagStatus.sliding:
      case BagStatus.inHand:
        return CornholeConfig.pointsOffBoard;
    }
  }

  CornholeBag copyWith({
    int? id,
    CornholePlayer? owner,
    Vector3? position,
    Vector3? velocity,
    BagStatus? status,
    double? rotation,
    double? angularVelocity,
    bool? isAirmail,
    int? fallIntoHoleStep,
  }) {
    return CornholeBag(
      id: id ?? this.id,
      owner: owner ?? this.owner,
      position: position ?? this.position,
      velocity: velocity ?? this.velocity,
      status: status ?? this.status,
      rotation: rotation ?? this.rotation,
      angularVelocity: angularVelocity ?? this.angularVelocity,
      isAirmail: isAirmail ?? this.isAirmail,
      fallIntoHoleStep: fallIntoHoleStep ?? this.fallIntoHoleStep,
    );
  }
}

/// Cancellation scoring result for a completed round.
class RoundResult {
  final int roundNumber;
  final int redRawScore;
  final int blueRawScore;
  final int redNetScore;
  final int blueNetScore;
  final CornholePlayer? roundWinner;
  final String summary;

  const RoundResult({
    required this.roundNumber,
    required this.redRawScore,
    required this.blueRawScore,
    required this.redNetScore,
    required this.blueNetScore,
    required this.roundWinner,
    required this.summary,
  });

  /// Calculates cancellation score from thrown bags.
  factory RoundResult.calculate({
    required int roundNumber,
    required List<CornholeBag> bags,
  }) {
    int redRaw = 0;
    int blueRaw = 0;

    for (final bag in bags) {
      if (bag.owner == CornholePlayer.red) {
        redRaw += bag.scoreValue;
      } else {
        blueRaw += bag.scoreValue;
      }
    }

    int redNet = 0;
    int blueNet = 0;
    CornholePlayer? winner;
    String summary;

    if (redRaw > blueRaw) {
      redNet = redRaw - blueRaw;
      winner = CornholePlayer.red;
      summary = 'Red +$redNet points ($redRaw vs $blueRaw)';
    } else if (blueRaw > redRaw) {
      blueNet = blueRaw - redRaw;
      winner = CornholePlayer.blue;
      summary = 'Blue +$blueNet points ($blueRaw vs $redRaw)';
    } else {
      summary = 'Round tied at $redRaw points (cancelled out)';
    }

    return RoundResult(
      roundNumber: roundNumber,
      redRawScore: redRaw,
      blueRawScore: blueRaw,
      redNetScore: redNet,
      blueNetScore: blueNet,
      roundWinner: winner,
      summary: summary,
    );
  }
}

/// Overall match state.
class CornholeMatchState {
  final CornholeGameMode mode;
  final int currentRound; // 1..CornholeConfig.maxRounds
  final int redTotalScore;
  final int blueTotalScore;
  final CornholePlayer activePlayer;
  final List<CornholeBag> activeBags;
  final int redBagsRemaining;
  final int blueBagsRemaining;
  final bool isRoundComplete;
  final bool isMatchOver;
  final CornholePlayer? matchWinner;
  final String? announcement;
  final double windSpeedX;
  final List<RoundResult> roundHistory;

  const CornholeMatchState({
    required this.mode,
    required this.currentRound,
    required this.redTotalScore,
    required this.blueTotalScore,
    required this.activePlayer,
    required this.activeBags,
    required this.redBagsRemaining,
    required this.blueBagsRemaining,
    required this.isRoundComplete,
    required this.isMatchOver,
    required this.matchWinner,
    required this.announcement,
    required this.windSpeedX,
    required this.roundHistory,
  });

  factory CornholeMatchState.initial({
    CornholeGameMode mode = CornholeGameMode.passAndPlay,
    double initialWind = 0.0,
  }) {
    return CornholeMatchState(
      mode: mode,
      currentRound: 1,
      redTotalScore: 0,
      blueTotalScore: 0,
      activePlayer: CornholePlayer.red,
      activeBags: [],
      redBagsRemaining: CornholeConfig.bagsPerPlayerPerRound,
      blueBagsRemaining: CornholeConfig.bagsPerPlayerPerRound,
      isRoundComplete: false,
      isMatchOver: false,
      matchWinner: null,
      announcement: 'Round 1 - Red throws first!',
      windSpeedX: initialWind,
      roundHistory: [],
    );
  }

  CornholeMatchState copyWith({
    CornholeGameMode? mode,
    int? currentRound,
    int? redTotalScore,
    int? blueTotalScore,
    CornholePlayer? activePlayer,
    List<CornholeBag>? activeBags,
    int? redBagsRemaining,
    int? blueBagsRemaining,
    bool? isRoundComplete,
    bool? isMatchOver,
    CornholePlayer? matchWinner,
    String? announcement,
    double? windSpeedX,
    List<RoundResult>? roundHistory,
  }) {
    return CornholeMatchState(
      mode: mode ?? this.mode,
      currentRound: currentRound ?? this.currentRound,
      redTotalScore: redTotalScore ?? this.redTotalScore,
      blueTotalScore: blueTotalScore ?? this.blueTotalScore,
      activePlayer: activePlayer ?? this.activePlayer,
      activeBags: activeBags ?? this.activeBags,
      redBagsRemaining: redBagsRemaining ?? this.redBagsRemaining,
      blueBagsRemaining: blueBagsRemaining ?? this.blueBagsRemaining,
      isRoundComplete: isRoundComplete ?? this.isRoundComplete,
      isMatchOver: isMatchOver ?? this.isMatchOver,
      matchWinner: matchWinner ?? this.matchWinner,
      announcement: announcement ?? this.announcement,
      windSpeedX: windSpeedX ?? this.windSpeedX,
      roundHistory: roundHistory ?? this.roundHistory,
    );
  }
}
