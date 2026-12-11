import 'dart:async';
import 'snl_controller.dart';
import 'snl_game_state.dart';

/// Drives computer-controlled players (`player.isBot == true`) in Snakes & Ladders.
///
/// Mirrors [LudoComputerPlayer]'s safety guarantees:
/// - Only calls [SnlController.rollDice] — never mutates state directly.
/// - Guards against double-scheduling and cancels cleanly on dispose/restart.
class SnlBotRunner {
  final SnlController controller;
  final Duration actionDelay;

  bool _cancelled = false;
  bool _scheduled = false;
  Timer? _timer;

  SnlBotRunner({
    required this.controller,
    this.actionDelay = const Duration(milliseconds: 520),
  });

  void onStateChanged() {
    if (_cancelled) return;
    final state = controller.state;
    if (state.isGameOver) return;
    if (!state.currentPlayer.isBot) return;
    if (_scheduled || controller.isProcessingAction) return;
    if (state.phase != SnlTurnPhase.waitingForRoll) return;

    _scheduled = true;
    _timer?.cancel();
    _timer = Timer(actionDelay, () async {
      _timer = null;
      _scheduled = false;
      if (_cancelled) return;
      final latest = controller.state;
      if (latest.isGameOver || !latest.currentPlayer.isBot) return;
      if (!latest.canRollDice || controller.isProcessingAction) {
        onStateChanged();
        return;
      }
      await controller.rollDice();
      onStateChanged();
    });
  }

  void cancel() {
    _cancelled = true;
    _scheduled = false;
    _timer?.cancel();
    _timer = null;
  }

  void reset() {
    _cancelled = false;
    _scheduled = false;
    _timer?.cancel();
    _timer = null;
  }
}
