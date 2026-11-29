enum TugPhase { countdown, playing, finished }

/// Pure state machine for 2-player simultaneous Tap Tug-of-War.
/// Player 1 pulls toward `-winThreshold`; Player 2 pulls toward `+winThreshold`.
class TugOfWarGame {
  final int winThreshold;
  TugPhase phase = TugPhase.countdown;
  int countdown = 3;
  int position = 0;
  int p1Taps = 0;
  int p2Taps = 0;
  int p1Wins = 0;
  int p2Wins = 0;
  int winner = 0;

  TugOfWarGame({this.winThreshold = 15});

  /// Normalized marker position in `[-1.0, 1.0]`.
  double get normalized => (position / winThreshold).clamp(-1.0, 1.0);

  void tickCountdown() {
    if (phase != TugPhase.countdown) return;
    if (countdown > 1) {
      countdown--;
    } else {
      countdown = 0;
      phase = TugPhase.playing;
    }
  }

  /// Starts immediately (useful in deterministic tests or skipping countdown).
  void startNow() {
    countdown = 0;
    phase = TugPhase.playing;
  }

  /// Registers a tap for [player] (`1` or `2`). Returns `true` if accepted.
  bool pull(int player) {
    if (phase != TugPhase.playing) return false;
    if (player == 1) {
      p1Taps++;
      position--;
      if (position <= -winThreshold) {
        position = -winThreshold;
        winner = 1;
        p1Wins++;
        phase = TugPhase.finished;
      }
      return true;
    }
    if (player == 2) {
      p2Taps++;
      position++;
      if (position >= winThreshold) {
        position = winThreshold;
        winner = 2;
        p2Wins++;
        phase = TugPhase.finished;
      }
      return true;
    }
    return false;
  }

  void rematch({bool keepScores = true}) {
    if (!keepScores) {
      p1Wins = 0;
      p2Wins = 0;
    }
    position = 0;
    p1Taps = 0;
    p2Taps = 0;
    winner = 0;
    countdown = 3;
    phase = TugPhase.countdown;
  }
}
