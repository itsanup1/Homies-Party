import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../cornhole_config.dart';
import '../models/cornhole_models.dart';

/// Throw plan produced by the Cornhole AI.
class AiThrowPlan {
  final Vector3 launchVelocity;
  final Offset simulatedDragOffset;
  final String strategyDescription;

  const AiThrowPlan({
    required this.launchVelocity,
    required this.simulatedDragOffset,
    required this.strategyDescription,
  });
}

/// Fair and tactical AI for Cornhole.
class CornholeAi {
  final math.Random _random;

  CornholeAi({math.Random? random}) : _random = random ?? math.Random();

  /// Computes a smart, humanized throw based on the current board state and wind.
  AiThrowPlan computeThrow({
    required CornholeMatchState matchState,
    required CornholePlayer aiPlayer,
  }) {
    double targetX = CornholeConfig.holeCenterX;
    double targetY = CornholeConfig.holeCenterY;
    String strategy = 'Aiming for the hole';

    // Tactical scan of bags currently on board
    final opponent = aiPlayer.opponent;
    final opponentBagsOnBoard = matchState.activeBags
        .where((b) => b.owner == opponent && b.status == BagStatus.onBoard)
        .toList();
    final myBagsOnBoard = matchState.activeBags
        .where((b) => b.owner == aiPlayer && b.status == BagStatus.onBoard)
        .toList();

    // 1. Check if AI can bump its own bag into the hole
    CornholeBag? pushCandidate;
    for (final bag in myBagsOnBoard) {
      final d = math.sqrt(
        math.pow(bag.position.x - CornholeConfig.holeCenterX, 2) +
            math.pow(bag.position.y - CornholeConfig.holeCenterY, 2),
      );
      if (d <= 18.0 && bag.position.y < CornholeConfig.holeCenterY) {
        pushCandidate = bag;
        break;
      }
    }

    // 2. Check if opponent has a scoring bag blocking the hole
    CornholeBag? blockCandidate;
    for (final bag in opponentBagsOnBoard) {
      final d = math.sqrt(
        math.pow(bag.position.x - CornholeConfig.holeCenterX, 2) +
            math.pow(bag.position.y - CornholeConfig.holeCenterY, 2),
      );
      if (d <= 16.0) {
        blockCandidate = bag;
        break;
      }
    }

    final roll = _random.nextDouble();
    if (pushCandidate != null && roll < 0.40) {
      // Aim slightly behind own bag to bump it in
      targetX = pushCandidate.position.x;
      targetY = pushCandidate.position.y - 4.0;
      strategy = 'Pushing own bag into hole';
    } else if (blockCandidate != null && roll < 0.75) {
      // Aim directly into opponent bag to knock it off or away
      targetX = blockCandidate.position.x;
      targetY = blockCandidate.position.y;
      strategy = 'Knocking opponent bag off';
    }

    // Solve ballistic launch velocity
    final releaseX = 0.0;
    final releaseY = -CornholeConfig.throwDistance;
    final releaseZ = CornholeConfig.releaseHeight;

    final targetZ = CornholeConfig.boardFrontHeight +
        (targetY / CornholeConfig.boardLength) *
            (CornholeConfig.boardBackHeight - CornholeConfig.boardFrontHeight);

    final deltaY = targetY - releaseY;
    final deltaZ = targetZ - releaseZ;

    // Pitch angle
    const pitch = CornholeConfig.basePitchAngle;
    final tanPitch = math.tan(pitch);
    final cosPitch = math.cos(pitch);

    final numerator = CornholeConfig.gravity * deltaY * deltaY;
    final denominator = 2.0 * cosPitch * cosPitch * (deltaY * tanPitch - deltaZ);

    double speed;
    if (denominator > 0) {
      speed = math.sqrt(numerator / denominator);
    } else {
      speed = (CornholeConfig.minLaunchSpeed + CornholeConfig.maxLaunchSpeed) / 2.0;
    }

    // Clamp speed to realistic physical limits
    speed = speed.clamp(
      CornholeConfig.minLaunchSpeed,
      CornholeConfig.maxLaunchSpeed,
    );

    // Flight time estimate
    final vyIdeal = speed * math.cos(pitch);
    final flightTime = deltaY / vyIdeal;

    // Wind compensation on lateral X
    final estimatedWindDrift = matchState.windSpeedX *
        CornholeConfig.airDrag *
        25.0 *
        flightTime *
        flightTime;
    final compensatedTargetX = targetX - estimatedWindDrift;
    final vxIdeal = (compensatedTargetX - releaseX) / flightTime;
    final vzIdeal = speed * math.sin(pitch);

    // Human error variance
    final angleError = (_random.nextDouble() * 2.0 - 1.0) *
        CornholeConfig.randomAngleVarianceMax;
    final speedErrorMult = 1.0 +
        (_random.nextDouble() * 2.0 - 1.0) *
            CornholeConfig.randomPowerVarianceMax;

    final finalVx = (vxIdeal + speed * math.sin(angleError)) * speedErrorMult;
    final finalVy = vyIdeal * speedErrorMult;
    final finalVz = vzIdeal * speedErrorMult;

    // Map velocity to simulated UI drag offset
    final dragFraction = (speed * speedErrorMult - CornholeConfig.minLaunchSpeed) /
        (CornholeConfig.maxLaunchSpeed - CornholeConfig.minLaunchSpeed);
    final clampedDragDist = (CornholeConfig.minDragDistance +
            dragFraction *
                (CornholeConfig.maxDragDistance - CornholeConfig.minDragDistance))
        .clamp(CornholeConfig.minDragDistance, CornholeConfig.maxDragDistance);

    final dragDy = -clampedDragDist; // Flick forward toward the board
    final dragDx = finalVx * 0.18;

    return AiThrowPlan(
      launchVelocity: Vector3(finalVx, finalVy, finalVz),
      simulatedDragOffset: Offset(dragDx, dragDy),
      strategyDescription: strategy,
    );
  }
}
