import '../bowling_config.dart';
import '../models/bowling_models.dart';

/// Pure Dart Ten-Pin Bowling scoring engine for a 4-frame match.
class BowlingScoring {
  const BowlingScoring._();

  /// Calculates and updates both frame scores and cumulative scores for a player.
  static void recalculateScores(List<BowlingFrame> frames) {
    // Flatten all rolls sequentially to easily peek ahead for strike/spare bonuses.
    // Each roll record stores which frame and roll it was.
    final List<int> allRolls = [];
    final List<int> rollFrameIndex = [];

    for (int f = 0; f < frames.length; f++) {
      final frame = frames[f];
      if (frame.roll1 != null) {
        allRolls.add(frame.roll1!);
        rollFrameIndex.add(f);
      }
      if (frame.roll2 != null) {
        allRolls.add(frame.roll2!);
        rollFrameIndex.add(f);
      }
      if (frame.roll3 != null && f == BowlingConfig.totalFrames - 1) {
        allRolls.add(frame.roll3!);
        rollFrameIndex.add(f);
      }
    }

    int rollPointer = 0;
    int? runningTotal = 0;

    for (int f = 0; f < frames.length; f++) {
      final frame = frames[f];

      if (f < BowlingConfig.totalFrames - 1) {
        // --- Frames 1 to 3 ---
        if (rollPointer >= allRolls.length) {
          frame.frameScore = null;
          frame.cumulativeScore = null;
          continue;
        }

        final r1 = allRolls[rollPointer];
        if (r1 == 10) {
          // STRIKE in frames 1-3
          if (rollPointer + 2 < allRolls.length) {
            final bonus1 = allRolls[rollPointer + 1];
            final bonus2 = allRolls[rollPointer + 2];
            final fScore = 10 + bonus1 + bonus2;
            frame.frameScore = fScore;
            if (runningTotal != null) {
              runningTotal += fScore;
              frame.cumulativeScore = runningTotal;
            } else {
              frame.cumulativeScore = null;
            }
          } else {
            // Awaiting bonus rolls
            frame.frameScore = null;
            frame.cumulativeScore = null;
            runningTotal = null;
          }
          rollPointer += 1;
        } else {
          // Not a strike
          if (rollPointer + 1 < allRolls.length) {
            final r2 = allRolls[rollPointer + 1];
            if (r1 + r2 == 10) {
              // SPARE in frames 1-3
              if (rollPointer + 2 < allRolls.length) {
                final bonus = allRolls[rollPointer + 2];
                final fScore = 10 + bonus;
                frame.frameScore = fScore;
                if (runningTotal != null) {
                  runningTotal += fScore;
                  frame.cumulativeScore = runningTotal;
                } else {
                  frame.cumulativeScore = null;
                }
              } else {
                // Awaiting 1 bonus roll
                frame.frameScore = null;
                frame.cumulativeScore = null;
                runningTotal = null;
              }
            } else {
              // OPEN FRAME
              final fScore = r1 + r2;
              frame.frameScore = fScore;
              if (runningTotal != null) {
                runningTotal += fScore;
                frame.cumulativeScore = runningTotal;
              } else {
                frame.cumulativeScore = null;
              }
            }
            rollPointer += 2;
          } else {
            // Only roll 1 completed
            frame.frameScore = null;
            frame.cumulativeScore = null;
            runningTotal = null;
            rollPointer += 1;
          }
        }
      } else {
        // --- 4th Frame (Final Frame) ---
        if (frame.roll1 == null) {
          frame.frameScore = null;
          frame.cumulativeScore = null;
          continue;
        }

        final r1 = frame.roll1!;
        if (r1 == 10) {
          // Strike on roll 1: needs roll2 and roll3
          if (frame.roll2 != null && frame.roll3 != null) {
            final fScore = 10 + frame.roll2! + frame.roll3!;
            frame.frameScore = fScore;
            if (runningTotal != null) {
              runningTotal += fScore;
              frame.cumulativeScore = runningTotal;
            } else {
              frame.cumulativeScore = null;
            }
          } else {
            frame.frameScore = null;
            frame.cumulativeScore = null;
          }
        } else if (frame.roll2 != null) {
          final r2 = frame.roll2!;
          if (r1 + r2 == 10) {
            // Spare on roll 2: needs roll3
            if (frame.roll3 != null) {
              final fScore = 10 + frame.roll3!;
              frame.frameScore = fScore;
              if (runningTotal != null) {
                runningTotal += fScore;
                frame.cumulativeScore = runningTotal;
              } else {
                frame.cumulativeScore = null;
              }
            } else {
              frame.frameScore = null;
              frame.cumulativeScore = null;
            }
          } else {
            // Open frame (r1 + r2 < 10)
            final fScore = r1 + r2;
            frame.frameScore = fScore;
            if (runningTotal != null) {
              runningTotal += fScore;
              frame.cumulativeScore = runningTotal;
            } else {
              frame.cumulativeScore = null;
            }
          }
        } else {
          frame.frameScore = null;
          frame.cumulativeScore = null;
        }
      }
    }
  }

  /// Formats the score symbol for UI display: 'X', '/', '-', or number.
  static String formatRollSymbol(int? roll, {int? previousRoll, bool isFirstRoll = true}) {
    if (roll == null) return '';
    if (isFirstRoll) {
      if (roll == 10) return 'X';
      if (roll == 0) return '-';
      return roll.toString();
    } else {
      // Second or third roll
      if (roll == 10) return 'X';
      if (previousRoll != null && previousRoll < 10 && previousRoll + roll == 10) {
        return '/';
      }
      if (roll == 0) return '-';
      return roll.toString();
    }
  }
}
