import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/player_color.dart';
import '../services/sound_service.dart';
import 'snl_config.dart';
import 'snl_game_state.dart';
import 'snl_player.dart';

/// Snakes & Ladders game controller.
///
/// Rules implemented:
/// - Roll dice to get 1–6.
/// - Exactly ONE dice roll per turn for every player (no bonus on 6).
/// - Token starts off-board (position 0) and enters at the rolled number on first move.
/// - Exact roll needed to reach 100 — overshooting leaves the token in place and passes turn.
/// - Landing on a snake head slides down to the snake tail, then passes turn.
/// - Landing on a ladder bottom climbs up to the ladder top, then passes turn.
/// - First player to reach cell 100 wins.
/// - Turn strictly advances in sequential order: Player 1 → Player 2 → Player 3 → Player 4.
/// - Only the current player can roll; all input is locked during animations.
class SnlController extends ChangeNotifier {
  late SnlGameState _state;
  final Random _random;
  final bool enableDelays;
  final Duration rollDuration;
  final Duration stepDuration;
  final Duration slideDelay;
  final Duration autoSkipDuration;

  bool _isProcessingAction = false;
  bool _vsComputer = false;
  int _actionSequence = 0;

  // Lightweight match statistics for the end-of-game summary
  int totalRolls = 0;
  int laddersClimbed = 0;
  int snakesHit = 0;

  SnlController({
    int playerCount = 4,
    bool vsComputer = false,
    List<PlayerColor>? customColors,
    Random? random,
    this.enableDelays = true,
    this.rollDuration = const Duration(milliseconds: 300),
    this.stepDuration = const Duration(milliseconds: 90),
    this.slideDelay = const Duration(milliseconds: 220),
    this.autoSkipDuration = const Duration(milliseconds: 650),
  }) : _random = random ?? Random() {
    initGame(
      playerCount: playerCount,
      vsComputer: vsComputer,
      customColors: customColors,
    );
  }

  SnlGameState get state => _state;
  bool get isProcessingAction => _isProcessingAction;
  bool get vsComputer => _vsComputer;

  /// Initialises a new game.
  /// 2 players: Red & Yellow.
  /// 3 players: Red, Green, Yellow.
  /// 4 players: Red, Green, Yellow, Blue.
  /// When [vsComputer] is true, seat 0 is human ("You") and seats 1..n-1 are CPU bots.
  void initGame({
    int playerCount = 4,
    bool vsComputer = false,
    List<PlayerColor>? customColors,
  }) {
    _vsComputer = vsComputer;
    final List<PlayerColor> colors;
    if (customColors != null && customColors.isNotEmpty) {
      colors = customColors;
    } else {
      switch (playerCount) {
        case 2:
          colors = [PlayerColor.red, PlayerColor.yellow];
          break;
        case 3:
          colors = [PlayerColor.red, PlayerColor.green, PlayerColor.yellow];
          break;
        default:
          colors = [
            PlayerColor.red,
            PlayerColor.green,
            PlayerColor.yellow,
            PlayerColor.blue,
          ];
      }
    }

    final players = <SnlPlayer>[
      for (int i = 0; i < colors.length; i++)
        SnlPlayer.initial(
          colors[i],
          isBot: vsComputer && i > 0,
          name: vsComputer
              ? (i == 0
                  ? 'You'
                  : (colors.length == 2 ? 'CPU' : 'Bot $i'))
              : null,
        ),
    ];

    _actionSequence++;
    _isProcessingAction = false;
    totalRolls = 0;
    laddersClimbed = 0;
    snakesHit = 0;

    _state = SnlGameState(
      players: players,
      currentPlayerIndex: 0,
      phase: SnlTurnPhase.waitingForRoll,
      message: vsComputer
          ? 'Your turn — tap the dice to roll!'
          : "${players[0].name}'s turn. Roll the dice!",
      actionSequenceId: _actionSequence,
    );

    notifyListeners();
  }

  /// For deterministic testing only.
  @visibleForTesting
  void setStateForTesting(SnlGameState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Rolls the dice. [forcedValue] is for tests.
  Future<void> rollDice({int? forcedValue}) async {
    if (!_state.canRollDice || _isProcessingAction) return;

    _isProcessingAction = true;
    final currentSeq = ++_actionSequence;
    totalRolls++;

    _state = _state.copyWith(
      phase: SnlTurnPhase.rollingDice,
      clearDiceValue: true,
      message: '${_state.currentPlayer.name} is rolling...',
      actionSequenceId: currentSeq,
    );
    SoundService.instance.playVariant('snl_dice', 4);
    notifyListeners();

    if (enableDelays) {
      await Future<void>.delayed(rollDuration);
      if (currentSeq != _actionSequence) return;
    }

    final rolled = forcedValue ?? (_random.nextInt(6) + 1);

    // Update dice display, then animate the move
    _state = _state.copyWith(
      diceValue: rolled,
      phase: SnlTurnPhase.animatingMove,
      message: '${_state.currentPlayer.name} rolled $rolled!',
      actionSequenceId: currentSeq,
    );
    SoundService.instance.playVariant('snl_dice', 4);
    notifyListeners();

    await _executeMove(rolled, currentSeq);
  }

  /// Executes the token movement after a dice roll.
  Future<void> _executeMove(int rolled, int currentSeq) async {
    final playerIndex = _state.currentPlayerIndex;
    final player = _state.players[playerIndex];
    final currentPos = player.position;

    final rawTarget = currentPos + rolled;

    // Overshoot check: if rawTarget > 100, stay in place
    if (rawTarget > 100) {
      _state = _state.copyWith(
        phase: SnlTurnPhase.animatingMove,
        message:
            'Rolled $rolled — overshot 100! Need exact ${100 - currentPos} to win.',
        actionSequenceId: currentSeq,
      );
      notifyListeners();

      if (enableDelays) {
        await Future<void>.delayed(autoSkipDuration);
        if (currentSeq != _actionSequence) return;
      }

      _advanceToNextPlayer();
      _isProcessingAction = false;
      return;
    }

    // Animate step-by-step from currentPos to rawTarget
    for (int pos = currentPos + 1; pos <= rawTarget; pos++) {
      final updatedPlayers = List<SnlPlayer>.from(_state.players);
      updatedPlayers[playerIndex] = player.copyWith(position: pos);
      _state = _state.copyWith(
        players: updatedPlayers,
        phase: SnlTurnPhase.animatingMove,
        actionSequenceId: currentSeq,
      );
      SoundService.instance.playVariant('snl_step', 4);
      notifyListeners();

      if (enableDelays) {
        await Future<void>.delayed(stepDuration);
        if (currentSeq != _actionSequence) return;
      }
    }

    await _resolveLanding(playerIndex, rawTarget, currentSeq);
  }

  Future<void> _resolveLanding(
    int playerIndex,
    int landedCell,
    int currentSeq,
  ) async {
    if (landedCell == 100) {
      final updatedPlayers = List<SnlPlayer>.from(_state.players);
      updatedPlayers[playerIndex] =
          updatedPlayers[playerIndex].copyWith(hasWon: true, position: 100);

      _state = _state.copyWith(
        players: updatedPlayers,
        winner: updatedPlayers[playerIndex],
        phase: SnlTurnPhase.gameWon,
        message: updatedPlayers[playerIndex].name == 'You'
            ? 'You reached 100 and won!'
            : '${updatedPlayers[playerIndex].name} reached 100 and wins!',
        actionSequenceId: currentSeq,
      );
      _isProcessingAction = false;
      SoundService.instance.play('snl_win');
      notifyListeners();
      return;
    }

    // Check for snake
    final snakeTail = SnlConfig.snakeTail(landedCell);
    if (snakeTail != null) {
      snakesHit++;
      _state = _state.copyWith(
        phase: SnlTurnPhase.animatingSnake,
        message: 'Snake at $landedCell! Sliding down to $snakeTail...',
        actionSequenceId: currentSeq,
      );
      SoundService.instance.play('snl_snake');
      notifyListeners();

      if (enableDelays) {
        await Future<void>.delayed(slideDelay);
        if (currentSeq != _actionSequence) return;
      }

      final updatedPlayers = List<SnlPlayer>.from(_state.players);
      updatedPlayers[playerIndex] =
          updatedPlayers[playerIndex].copyWith(position: snakeTail);
      _state = _state.copyWith(
        players: updatedPlayers,
        phase: SnlTurnPhase.animatingSnake,
        message: 'Slid down from $landedCell to $snakeTail!',
        actionSequenceId: currentSeq,
      );
      notifyListeners();

      if (enableDelays) {
        await Future<void>.delayed(const Duration(milliseconds: 580));
        if (currentSeq != _actionSequence) return;
      }

      _advanceToNextPlayer();
      _isProcessingAction = false;
      return;
    }

    // Check for ladder
    final ladderTop = SnlConfig.ladderTop(landedCell);
    if (ladderTop != null) {
      laddersClimbed++;
      _state = _state.copyWith(
        phase: SnlTurnPhase.animatingLadder,
        message: 'Ladder at $landedCell! Climbing up to $ladderTop...',
        actionSequenceId: currentSeq,
      );
      notifyListeners();
      for (int rung = 1; rung <= 6; rung++) {
        SoundService.instance.playEscalating('snl_ladder', rung, 6);
        if (enableDelays) {
          await Future<void>.delayed(const Duration(milliseconds: 55));
          if (currentSeq != _actionSequence) return;
        }
      }

      if (enableDelays) {
        await Future<void>.delayed(slideDelay);
        if (currentSeq != _actionSequence) return;
      }

      final updatedPlayers = List<SnlPlayer>.from(_state.players);
      updatedPlayers[playerIndex] =
          updatedPlayers[playerIndex].copyWith(position: ladderTop);
      _state = _state.copyWith(
        players: updatedPlayers,
        phase: SnlTurnPhase.animatingLadder,
        message: 'Climbed ladder from $landedCell to $ladderTop!',
        actionSequenceId: currentSeq,
      );
      notifyListeners();

      if (enableDelays) {
        await Future<void>.delayed(const Duration(milliseconds: 580));
        if (currentSeq != _actionSequence) return;
      }

      _advanceToNextPlayer();
      _isProcessingAction = false;
      return;
    }

    // Normal landing on cell without snake or ladder
    if (enableDelays) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      if (currentSeq != _actionSequence) return;
    }

    _advanceToNextPlayer();
    _isProcessingAction = false;
  }

  /// Advances turn strictly in sequence: Player 0 → 1 → 2 → 3 → 0.
  void _advanceToNextPlayer() {
    _isProcessingAction = false;
    final nextIndex = (_state.currentPlayerIndex + 1) % _state.players.length;
    final nextPlayer = _state.players[nextIndex];

    _state = _state.copyWith(
      currentPlayerIndex: nextIndex,
      clearDiceValue: true,
      phase: SnlTurnPhase.waitingForRoll,
      message: nextPlayer.isBot
          ? '${nextPlayer.name} is getting ready...'
          : (nextPlayer.name == 'You'
              ? 'Your turn — tap the dice to roll!'
              : "${nextPlayer.name}'s turn. Roll the dice!"),
      actionSequenceId: _actionSequence,
    );
    notifyListeners();
  }
}
