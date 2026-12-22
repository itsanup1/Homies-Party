enum TugPhase { countdown, playing, finished }

/// Pure state machine for 2-player simultaneous Tap Tug-of-War.
/// Player 1 pulls toward `-winThreshold`; Player 2 pulls toward `+winThreshold`.
class TugOfWarGame {
  final int winThreshold;
  final int matchDurationSeconds;
  TugPhase phase = TugPhase.countdown;
  int countdown = 3;
  int secondsRemaining;
  int position = 0;
  int p1Taps = 0;
  int p2Taps = 0;
  int p1Wins = 0;
  int p2Wins = 0;
  int winner = 0;

  /// Power meter charge `[0.0, 1.0]` and active boost state for each team.
  double p1Power = 0.0;
  double p2Power = 0.0;
  bool p1PowerActive = false;
  bool p2PowerActive = false;

  TugOfWarGame({
    this.winThreshold = 15,
    this.matchDurationSeconds = 25,
  }) : secondsRemaining = matchDurationSeconds;

  /// Normalized marker position in `[-1.0, 1.0]`.
  double get normalized => (position / winThreshold).clamp(-1.0, 1.0);

  int get p1DisplayScore => 1000 + p1Wins * 250 + p1Taps * 20;
  int get p2DisplayScore => 1000 + p2Wins * 250 + p2Taps * 20;

  void tickCountdown() {
    if (phase != TugPhase.countdown) return;
    if (countdown > 1) {
      countdown--;
    } else {
      countdown = 0;
      phase = TugPhase.playing;
    }
  }

  /// Ticks the match timer by 1 second during [TugPhase.playing].
  void tickMatchTimer() {
    if (phase != TugPhase.playing) return;
    if (secondsRemaining > 1) {
      secondsRemaining--;
    } else {
      secondsRemaining = 0;
      if (position < 0) {
        winner = 1;
        p1Wins++;
      } else if (position > 0) {
        winner = 2;
        p2Wins++;
      } else {
        winner = p1Taps >= p2Taps ? 1 : 2;
        if (winner == 1) {
          p1Wins++;
        } else {
          p2Wins++;
        }
      }
      phase = TugPhase.finished;
    }
  }

  /// Starts immediately (useful in deterministic tests or skipping countdown).
  void startNow() {
    countdown = 0;
    phase = TugPhase.playing;
  }

  /// Activates a power surge for [player] if charged (or always in arcade boost).
  bool activatePower(int player) {
    if (phase != TugPhase.playing) return false;
    if (player == 1 && p1Power >= 0.35 && !p1PowerActive) {
      p1PowerActive = true;
      p1Power = 0.0;
      return true;
    }
    if (player == 2 && p2Power >= 0.35 && !p2PowerActive) {
      p2PowerActive = true;
      p2Power = 0.0;
      return true;
    }
    return false;
  }

  /// Registers a tap for [player] (`1` or `2`). Returns `true` if accepted.
  bool pull(int player) {
    if (phase != TugPhase.playing) return false;
    if (player == 1) {
      p1Taps++;
      p1Power = (p1Power + 0.14).clamp(0.0, 1.0);
      final step = p1PowerActive ? 2 : 1;
      position -= step;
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
      p2Power = (p2Power + 0.14).clamp(0.0, 1.0);
      final step = p2PowerActive ? 2 : 1;
      position += step;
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
    p1Power = 0.0;
    p2Power = 0.0;
    p1PowerActive = false;
    p2PowerActive = false;
    winner = 0;
    countdown = 3;
    secondsRemaining = matchDurationSeconds;
    phase = TugPhase.countdown;
  }
}
