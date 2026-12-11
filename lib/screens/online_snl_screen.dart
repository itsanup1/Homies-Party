import 'dart:async';
import 'package:flutter/material.dart';

import '../models/player_color.dart';
import '../network/network.dart';
import '../services/sound_service.dart';
import '../snl/snl_board_widget.dart';
import '../snl/snl_dice_widget.dart';
import '../snl/snl_game_state.dart';
import '../snl/snl_player.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'online_reactions.dart';
import 'round_game_widgets.dart';

const _onlineColors = [
  PlayerColor.red,
  PlayerColor.green,
  PlayerColor.yellow,
  PlayerColor.blue,
];

/// Converts the server's game state into [SnlGameState] so [SnlBoardWidget]
/// can render it. Names come from [room] players.
SnlGameState snlStateFromServer(Room room, Map<String, dynamic> server) {
  final raw = (server['players'] as List).cast<Map>();
  final winnerId = server['winnerId'] as String?;
  final players = <SnlPlayer>[
    for (var i = 0; i < raw.length; i++)
      SnlPlayer(
        color: _onlineColors[i % _onlineColors.length],
        name: room.getPlayer(raw[i]['userId'] as String)?.nickname ?? 'Player',
        position: raw[i]['position'] as int,
        hasWon: raw[i]['userId'] == winnerId,
      ),
  ];
  final turn = (server['turn'] as int).clamp(0, players.length - 1);
  final winner = winnerId == null ? null : players.firstWhere((p) => p.hasWon);
  return SnlGameState(
    players: players,
    currentPlayerIndex: turn,
    diceValue: server['lastRoll'] as int?,
    phase: winner != null ? SnlTurnPhase.gameWon : SnlTurnPhase.waitingForRoll,
    winner: winner,
    message: winner != null
        ? '${winner.name} wins!'
        : "${players[turn].name}'s turn",
    actionSequenceId: (server['version'] as num?)?.toInt() ?? 0,
  );
}

/// Online Snakes & Ladders. The server rolls the dice and owns all state;
/// this screen renders a 3D tactile dice, fixed-height turn/status bars
/// (zero layout shifting), and replays each server move with soft SFX.
class OnlineSnlScreen extends StatefulWidget {
  final Room room;
  final String myUserId;

  /// Injectable for tests; defaults to the real connection.
  final GameSocket? socket;

  const OnlineSnlScreen({
    super.key,
    required this.room,
    required this.myUserId,
    this.socket,
  });

  @override
  State<OnlineSnlScreen> createState() => _OnlineSnlScreenState();
}

class _OnlineSnlScreenState extends State<OnlineSnlScreen> {
  late final OnlineGameSession _session = OnlineGameSession(
    room: widget.room,
    myUserId: widget.myUserId,
    socket: widget.socket ?? SocketService(),
  );

  int _lastSeenVersion = 0;
  List<int> _prevPositions = const [];
  int _replaySeq = 0;
  bool _isReplaying = false;
  bool _visualRolling = false;
  SnlGameState? _visualState;
  String? _eventNote;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _lastSeenVersion = _session.version;
    final initial = snlStateFromServer(_session.room, _session.state);
    _prevPositions = [for (final p in initial.players) p.position];
    _eventNote = _describeMove(_session.state, initial);
    _session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    _disposed = true;
    _replaySeq++;
    _session.removeListener(_onSessionChanged);
    _session.dispose();
    super.dispose();
  }

  void _onSessionChanged() {
    if (_disposed || !mounted) return;
    final currentVersion = _session.version;
    if (currentVersion <= _lastSeenVersion) return;

    final nextServer = _session.state;
    final nextState = snlStateFromServer(_session.room, nextServer);
    final oldPositions = _prevPositions;
    _lastSeenVersion = currentVersion;
    _prevPositions = [for (final p in nextState.players) p.position];

    final lastMove = nextServer['lastMove'] as Map?;
    final lastActor = (nextServer['lastActor'] as num?)?.toInt();
    final lastRoll = (nextServer['lastRoll'] as num?)?.toInt();

    if (lastMove != null &&
        lastActor != null &&
        lastActor >= 0 &&
        lastActor < nextState.players.length &&
        oldPositions.length == nextState.players.length) {
      final from = (lastMove['from'] as num).toInt();
      final landed = (lastMove['landed'] as num).toInt();
      final to = (lastMove['to'] as num).toInt();
      final event = lastMove['event'] as String? ?? 'move';
      unawaited(
        _playReplay(
          replayId: ++_replaySeq,
          oldPositions: oldPositions,
          targetState: nextState,
          actorIdx: lastActor,
          from: from,
          landed: landed,
          to: to,
          roll: lastRoll,
          event: event,
        ),
      );
    } else {
      _replaySeq++;
      setState(() {
        _isReplaying = false;
        _visualRolling = false;
        _visualState = null;
        _eventNote = _describeMove(nextServer, nextState);
      });
    }
  }

  String? _describeMove(Map<String, dynamic> server, SnlGameState state) {
    final move = server['lastMove'] as Map?;
    final actorIdx = (server['lastActor'] as num?)?.toInt();
    final roll = (server['lastRoll'] as num?)?.toInt();
    if (roll == null) return null;

    if (move == null || actorIdx == null || actorIdx >= state.players.length) {
      return 'Last roll: $roll';
    }
    final isMe = _session.players[actorIdx]['userId'] == _session.myUserId;
    final who = isMe ? 'You' : state.players[actorIdx].name;
    final landed = (move['landed'] as num).toInt();
    final to = (move['to'] as num).toInt();
    final event = move['event'] as String? ?? 'move';

    switch (event) {
      case 'win':
        return '$who rolled $roll and reached 100!';
      case 'ladder':
        return '$who rolled $roll — climbed ladder $landed → $to!';
      case 'snake':
        return '$who rolled $roll — slid down snake $landed → $to!';
      case 'overshoot':
        return '$who rolled $roll — overshot 100!';
      default:
        return '$who rolled $roll → square $to';
    }
  }

  Future<void> _playReplay({
    required int replayId,
    required List<int> oldPositions,
    required SnlGameState targetState,
    required int actorIdx,
    required int from,
    required int landed,
    required int to,
    required int? roll,
    required String event,
  }) async {
    bool stale() => _disposed || !mounted || replayId != _replaySeq;

    final actor = targetState.players[actorIdx];
    final isMe = _session.players[actorIdx]['userId'] == _session.myUserId;
    final who = isMe ? 'You' : actor.name;

    var workingPlayers = <SnlPlayer>[
      for (var i = 0; i < targetState.players.length; i++)
        targetState.players[i].copyWith(
          position: i == actorIdx ? from : oldPositions[i],
          hasWon: false,
        ),
    ];

    SoundService.instance.playDiceShake();
    setState(() {
      _isReplaying = true;
      _visualRolling = true;
      _eventNote = '$who rolling...';
      _visualState = SnlGameState(
        players: workingPlayers,
        currentPlayerIndex: actorIdx,
        diceValue: null,
        phase: SnlTurnPhase.rollingDice,
        message: '$who rolling...',
        actionSequenceId: targetState.actionSequenceId,
      );
    });

    await Future<void>.delayed(Duration(milliseconds: isMe ? 60 : 180));
    if (stale()) return;

    setState(() {
      _visualRolling = false;
      _visualState = _visualState?.copyWith(
        diceValue: roll,
        phase: SnlTurnPhase.animatingMove,
      );
    });

    if (event == 'overshoot') {
      SoundService.instance.playSoftOvershoot();
      setState(() {
        _eventNote = '$who rolled $roll — overshot 100!';
      });
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (stale()) return;
      _finishReplay(targetState);
      return;
    }

    setState(() {
      _eventNote = '$who rolled ${roll ?? ''}';
    });
    for (int pos = from + 1; pos <= landed; pos++) {
      workingPlayers = List<SnlPlayer>.from(workingPlayers);
      workingPlayers[actorIdx] = workingPlayers[actorIdx].copyWith(position: pos);
      setState(() {
        _visualState = _visualState?.copyWith(
          players: workingPlayers,
          phase: SnlTurnPhase.animatingMove,
        );
      });
      await Future<void>.delayed(const Duration(milliseconds: 90));
      if (stale()) return;
    }

    if (landed != to) {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (stale()) return;

      final isLadder = event == 'ladder';
      if (isLadder) {
        SoundService.instance.playLadderClimb();
      } else {
        SoundService.instance.playSnakeSlide();
      }

      workingPlayers = List<SnlPlayer>.from(workingPlayers);
      workingPlayers[actorIdx] = workingPlayers[actorIdx].copyWith(position: to);
      setState(() {
        _eventNote = isLadder
            ? '$who climbed ladder $landed → $to!'
            : '$who slid down snake $landed → $to!';
        _visualState = _visualState?.copyWith(
          players: workingPlayers,
          phase: isLadder
              ? SnlTurnPhase.animatingLadder
              : SnlTurnPhase.animatingSnake,
        );
      });

      await Future<void>.delayed(const Duration(milliseconds: 560));
      if (stale()) return;
    } else if (event == 'win') {
      SoundService.instance.playWin();
    } else {
      SoundService.instance.playTokenLand();
    }

    _finishReplay(targetState);
  }

  void _finishReplay(SnlGameState targetState) {
    if (_disposed || !mounted) return;
    setState(() {
      _isReplaying = false;
      _visualRolling = false;
      _visualState = null;
      _eventNote = _describeMove(_session.state, targetState);
    });
  }

  Future<void> _handleRoll({bool fromDiceTap = false}) async {
    if (_isReplaying || _session.busy || _session.isOver || !_session.myTurn) {
      return;
    }
    if (fromDiceTap) {
      SoundService.instance.playClick();
    }
    await _session.act();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppPalette.backgroundGradient,
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 700;
              final hPad = compact ? 10.0 : 14.0;
              final vPad = compact ? 6.0 : 10.0;
              final gap = compact ? 6.0 : 8.0;

              return Padding(
                padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, vPad),
                child: ListenableBuilder(
                  listenable: _session,
                  builder: (context, _) {
                    final s = _session;
                    final liveState = snlStateFromServer(s.room, s.state);
                    final displayState = _visualState ?? liveState;
                    final over = liveState.isGameOver;
                    final activeIdx = displayState.currentPlayerIndex;
                    final activePlayer = displayState.players[activeIdx];
                    final canRoll =
                        !over && s.myTurn && !s.busy && !_isReplaying;
                    final isRolling = _visualRolling || s.busy;

                    final statusText = over
                        ? (s.winnerId == s.myUserId
                            ? 'You win!'
                            : liveState.message)
                        : _isReplaying
                            ? (_eventNote ?? displayState.message)
                            : (s.myTurn
                                ? 'Your turn — roll!'
                                : liveState.message);

                    return Column(
                      children: [
                        SizedBox(
                          height: compact ? 38 : 42,
                          child: Row(
                            children: [
                              AppBackButton(size: compact ? 36 : 40),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Room ${s.room.code}',
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.heading.copyWith(
                                    fontSize: compact ? 18 : 20,
                                  ),
                                ),
                              ),
                              OnlineConnectionBanner(session: s),
                            ],
                          ),
                        ),
                        SizedBox(height: gap),
                        SizedBox(
                          height: compact ? 42 : 46,
                          child: Row(
                            children: [
                              Expanded(
                                child: _OnlineSnlStatusPill(
                                  key: const Key('online_snl_status'),
                                  text: statusText,
                                  color: activePlayer.primaryColor,
                                ),
                              ),
                              if (!over && s.hasTurnTimer) ...[
                                const SizedBox(width: 8),
                                ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(minWidth: 54),
                                  child: Center(
                                    child: CountdownText(
                                      deadlineMs:
                                          (s.state['turnDeadline'] as num)
                                              .toInt(),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        SizedBox(height: gap),
                        SizedBox(
                          height: compact ? 34 : 38,
                          child: _OnlineSnlTurnStrip(
                            players: displayState.players,
                            rawPlayers: s.players,
                            myUserId: s.myUserId,
                            currentIndex: activeIdx,
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: gap),
                            child: SnlBoardWidget(state: displayState),
                          ),
                        ),
                        SizedBox(
                          height: compact ? 20 : 24,
                          width: double.infinity,
                          child: Center(
                            child: Text(
                              s.error ?? (_eventNote ?? ''),
                              key: const Key('online_snl_note'),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppTextStyles.caption.copyWith(
                                color: s.error != null
                                    ? AppPalette.danger
                                    : AppPalette.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(height: compact ? 4 : 6),
                        SizedBox(
                          height: compact ? 56 : 62,
                          child: Row(
                            children: [
                              SnlDiceWidget(
                                key: const Key('online_snl_dice'),
                                value: displayState.diceValue,
                                isRolling: isRolling,
                                canRoll: canRoll,
                                playerColor: activePlayer.color,
                                accentColor: activePlayer.primaryColor,
                                size: compact ? 46 : 50,
                                onRoll: canRoll
                                    ? () => _handleRoll(fromDiceTap: true)
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: AppButton(
                                  key: const Key('online_snl_roll'),
                                  text: over
                                      ? (s.rematchLabel ?? 'Party over')
                                      : (s.myTurn ? 'Roll dice' : 'Waiting...'),
                                  height: compact ? 46 : 50,
                                  isLoading: s.busy,
                                  onPressed: over
                                      ? (s.rematchLabel == null
                                          ? null
                                          : s.rematch)
                                      : (canRoll ? () => _handleRoll() : null),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: compact ? 2 : 4),
                        OnlineReactions(session: s),
                      ],
                    );
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Fixed-height single-line status pill so turn/event text changes never
/// resize or shift the board below it.
class _OnlineSnlStatusPill extends StatelessWidget {
  final String text;
  final Color color;

  const _OnlineSnlStatusPill({
    super.key,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: text,
      excludeSemantics: true,
      child: Container(
        height: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppPalette.panel,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppPalette.ink, width: 2.5),
          boxShadow: const [
            BoxShadow(color: AppPalette.ink, offset: Offset(0, 3)),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(color: AppPalette.ink, width: 2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.heading.copyWith(fontSize: 17),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnlineSnlTurnStrip extends StatelessWidget {
  final List<SnlPlayer> players;
  final List<Map> rawPlayers;
  final String myUserId;
  final int currentIndex;

  const _OnlineSnlTurnStrip({
    required this.players,
    required this.rawPlayers,
    required this.myUserId,
    required this.currentIndex,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < players.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: _OnlineSeatPill(
              player: players[i],
              isActive: i == currentIndex && !players[i].hasWon,
              isMe: i < rawPlayers.length &&
                  rawPlayers[i]['userId'] == myUserId,
            ),
          ),
        ],
      ],
    );
  }
}

class _OnlineSeatPill extends StatelessWidget {
  final SnlPlayer player;
  final bool isActive;
  final bool isMe;

  const _OnlineSeatPill({
    required this.player,
    required this.isActive,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    final primary = player.primaryColor;
    final posText = player.hasWon
        ? '100'
        : (player.position == 0 ? 'Start' : '#${player.position}');
    final label = isMe ? 'You' : player.name;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: isActive
            ? Color.lerp(AppPalette.panel, primary, 0.25)
            : AppPalette.panel.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive ? primary : AppPalette.ink,
          width: 2.0,
        ),
        boxShadow: const [
          BoxShadow(color: AppPalette.ink, offset: Offset(0, 2)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: primary,
              shape: BoxShape.circle,
              border: Border.all(
                color: isActive ? Colors.white : AppPalette.ink,
                width: 1.4,
              ),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isActive ? Colors.white : AppPalette.textSecondary,
                fontSize: 11,
                fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 4),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 32),
            child: Text(
              posText,
              textAlign: TextAlign.right,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: player.hasWon ? AppPalette.confetti : Colors.white70,
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
