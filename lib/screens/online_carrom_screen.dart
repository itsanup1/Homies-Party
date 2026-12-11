import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../carrom/carrom_board_widget.dart';
import '../carrom/carrom_colors.dart';
import '../carrom/carrom_config.dart';
import '../carrom/carrom_controller.dart';
import '../carrom/carrom_game_state.dart';
import '../carrom/carrom_models.dart';
import '../carrom/carrom_vec2.dart';
import '../network/network.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'online_reactions.dart';
import 'round_game_widgets.dart';

CoinType _coinTypeFromWire(String raw) {
  switch (raw) {
    case 'white':
      return CoinType.white;
    case 'black':
      return CoinType.black;
    case 'queen':
      return CoinType.queen;
    default:
      return CoinType.white;
  }
}

QueenStatus _queenStatusFromWire(String? raw) {
  switch (raw) {
    case 'pendingCover':
      return QueenStatus.pendingCover;
    case 'covered':
      return QueenStatus.covered;
    default:
      return QueenStatus.onBoard;
  }
}

List<CarromCoin> _coinsFromWire(List raw) => [
      for (final c in raw.cast<Map>())
        CarromCoin(
          id: (c['id'] as num).toInt(),
          type: _coinTypeFromWire('${c['type']}'),
          position: CarromVec2(
            (c['x'] as num).toDouble(),
            (c['y'] as num).toDouble(),
          ),
          isPocketed: c['isPocketed'] == true,
        ),
    ];

/// Builds a [CarromGameState] snapshot from the server's Carrom state map.
CarromGameState carromStateFromServer(
  Map<String, dynamic> s, {
  String p1Name = 'White',
  String p2Name = 'Black',
  String? statusOverride,
}) {
  final players = (s['players'] as List).cast<Map>();
  final scores = (s['scores'] as List).cast<Map>();
  final s0 = scores[0];
  final s1 = scores.length > 1 ? scores[1] : const {};

  final p1 = CarromPlayer(
    id: CarromPlayerId.player1,
    name: p1Name,
    assignedCoin: CoinType.white,
    whiteCoinsPocketed: (s0['whitePocketed'] as num?)?.toInt() ?? 0,
    blackCoinsPocketed: (s0['blackPocketed'] as num?)?.toInt() ?? 0,
    hasCoveredQueen: s0['hasCoveredQueen'] == true,
  );
  final p2 = CarromPlayer(
    id: CarromPlayerId.player2,
    name: p2Name,
    assignedCoin: CoinType.black,
    whiteCoinsPocketed: (s1['whitePocketed'] as num?)?.toInt() ?? 0,
    blackCoinsPocketed: (s1['blackPocketed'] as num?)?.toInt() ?? 0,
    hasCoveredQueen: s1['hasCoveredQueen'] == true,
  );

  final turnIdx = (s['turn'] as num?)?.toInt() ?? 0;
  final currentTurn =
      turnIdx == 0 ? CarromPlayerId.player1 : CarromPlayerId.player2;
  final winnerId = s['winnerId'] as String?;
  final isDraw = s['draw'] == true;
  final isOver = winnerId != null || isDraw;
  CarromPlayerId? winner;
  if (winnerId != null) {
    winner = players.isNotEmpty && winnerId == players[0]['userId']
        ? CarromPlayerId.player1
        : CarromPlayerId.player2;
  }

  final strikerX = (s['strikerX'] as num?)?.toDouble() ??
      (CarromConfig.baselineMinX + CarromConfig.baselineMaxX) / 2.0;
  final strikerY = (s['strikerY'] as num?)?.toDouble() ??
      currentTurn.baselineY;
  final queenByIdx = (s['queenPocketedBy'] as num?)?.toInt();

  return CarromGameState(
    coins: _coinsFromWire((s['coins'] as List?) ?? const []),
    striker: CarromCoin(
      id: 999,
      type: CoinType.striker,
      position: CarromVec2(strikerX, strikerY),
      velocity: CarromVec2.zero,
    ),
    player1: p1,
    player2: p2,
    currentTurn: currentTurn,
    phase: isOver
        ? CarromTurnPhase.gameOver
        : CarromTurnPhase.positioningStriker,
    queenStatus: _queenStatusFromWire(s['queenStatus'] as String?),
    queenPocketedBy: queenByIdx == null
        ? null
        : (queenByIdx == 0 ? CarromPlayerId.player1 : CarromPlayerId.player2),
    winner: winner,
    statusMessage: statusOverride ?? '${s['statusMessage'] ?? ''}',
    strikerX: strikerX,
  );
}

/// Online 2-player Classic Carrom. Shots are simulated deterministically on the
/// server; both players animate each shot locally and snap cleanly to the
/// server's authoritative state on completion.
class OnlineCarromScreen extends StatefulWidget {
  final Room room;
  final String myUserId;

  /// Injectable for tests; defaults to the live Socket.IO connection.
  final GameSocket? socket;

  const OnlineCarromScreen({
    super.key,
    required this.room,
    required this.myUserId,
    this.socket,
  });

  @override
  State<OnlineCarromScreen> createState() => _OnlineCarromScreenState();
}

class _OnlineCarromScreenState extends State<OnlineCarromScreen>
    with SingleTickerProviderStateMixin {
  late final OnlineGameSession _session = OnlineGameSession(
    room: widget.room,
    myUserId: widget.myUserId,
    socket: widget.socket ?? SocketService(),
  );
  late final CarromController _controller = CarromController(
    initialState: _displayState(_session),
  );
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  int _lastVersion = 0;
  int _lastShotSeq = 0;
  bool _replaying = false;
  bool _submittedLocal = false;

  @override
  void initState() {
    super.initState();
    _lastVersion = _session.version;
    final shot = _session.state['lastShot'] as Map?;
    _lastShotSeq = (shot?['shotSeq'] as num?)?.toInt() ?? 0;

    _ticker = createTicker(_onTick);
    _controller.addListener(_onLocalControllerChanged);
    _session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _controller.removeListener(_onLocalControllerChanged);
    _ticker.dispose();
    _session.dispose();
    super.dispose();
  }

  CarromGameState _displayState(OnlineGameSession s) {
    final p0Id = s.players.isNotEmpty ? s.players[0]['userId'] as String? : null;
    final p1Id = s.players.length > 1 ? s.players[1]['userId'] as String? : null;
    final p1Name = p0Id == s.myUserId ? 'You' : s.nameOf(p0Id);
    final p2Name = p1Id == s.myUserId ? 'You' : s.nameOf(p1Id);
    return carromStateFromServer(
      s.state,
      p1Name: p1Name,
      p2Name: p2Name,
      statusOverride: _status(s),
    );
  }

  String _status(OnlineGameSession s) {
    if (s.winnerId != null) {
      return s.winnerId == s.myUserId
          ? 'You win!'
          : '${s.nameOf(s.winnerId)} wins!';
    }
    if (s.isDraw) return "It's a draw!";
    final msg = '${s.state['statusMessage'] ?? ''}';
    final turnPrefix = s.myTurn ? 'Your turn' : "${s.nameOf(s.currentUserId)}'s turn";
    return msg.isEmpty ? turnPrefix : '$turnPrefix · $msg';
  }

  void _startTicker() {
    if (!_ticker.isActive) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _stopTicker() {
    if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  void _onLocalControllerChanged() {
    if (!mounted) return;
    final st = _controller.state;

    // Local player released a shot on CarromBoardWidget -> send to server + animate.
    if (st.phase == CarromTurnPhase.simulating &&
        !_replaying &&
        !_submittedLocal &&
        _session.myTurn &&
        !_session.isOver) {
      _submittedLocal = true;
      final vel = st.striker.velocity;
      final speed = vel.length;
      final power = (speed / CarromConfig.maxShotSpeed).clamp(0.05, 1.0);
      final dir = speed > 1e-6 ? vel.normalized() : const CarromVec2(0, -1);
      _startTicker();
      _session.act({
        'strikerX': st.strikerX,
        'dx': dir.x,
        'dy': dir.y,
        'power': power,
      });
    } else if ((_replaying || _submittedLocal) &&
        st.phase != CarromTurnPhase.simulating) {
      // Simulation finished locally: snap cleanly to server truth if already received.
      _stopTicker();
      _replaying = false;
      _submittedLocal = false;
      _controller.setStateForTesting(_displayState(_session));
    }

    setState(() {});
  }

  void _onSessionChanged() {
    if (!mounted) return;
    final s = _session;
    if (s.version == _lastVersion) {
      setState(() {});
      return;
    }

    _lastVersion = s.version;
    final lastShot = s.state['lastShot'] as Map?;
    final shotSeq = (lastShot?['shotSeq'] as num?)?.toInt() ?? 0;

    if (!_replaying && !_submittedLocal && lastShot != null && shotSeq > _lastShotSeq) {
      _lastShotSeq = shotSeq;
      _replayShot(s, lastShot);
      return;
    }

    _lastShotSeq = shotSeq;
    if (_submittedLocal && _controller.state.phase == CarromTurnPhase.simulating) {
      // Let our local physics run cleanly to rest; _onLocalControllerChanged snaps on finish.
      setState(() {});
      return;
    }

    _stopTicker();
    _replaying = false;
    _submittedLocal = false;
    _controller.setStateForTesting(_displayState(s));
    setState(() {});
  }

  void _replayShot(OnlineGameSession s, Map lastShot) {
    final sx = (lastShot['strikerX'] as num).toDouble();
    final sy = (lastShot['strikerY'] as num).toDouble();
    final vx = (lastShot['vx'] as num).toDouble();
    final vy = (lastShot['vy'] as num).toDouble();
    final coinsBefore = _coinsFromWire(
      (lastShot['coinsBefore'] as List?) ?? const [],
    );
    final base = _displayState(s);

    _replaying = true;
    _controller.setStateForTesting(
      base.copyWith(
        coins: coinsBefore,
        striker: CarromCoin(
          id: 999,
          type: CoinType.striker,
          position: CarromVec2(sx, sy),
          velocity: CarromVec2(vx, vy),
        ),
        phase: CarromTurnPhase.simulating,
        strikerX: sx,
        statusMessage: 'Shot in motion...',
      ),
    );
    _startTicker();
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt = (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    final clampedDt = math.min(dt, 0.05);
    if (_controller.state.phase == CarromTurnPhase.simulating) {
      _controller.tick(clampedDt);
    } else {
      _stopTicker();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final st = _controller.state;
    final mine = s.indexOf(s.myUserId);
    final canShoot = s.myTurn &&
        !s.isOver &&
        !s.busy &&
        !_replaying &&
        !_submittedLocal &&
        st.phase != CarromTurnPhase.simulating;
    final activeIdx = s.state['turn'] as int? ?? 0;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppPalette.backgroundGradient,
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              children: [
                Row(
                  children: [
                    const AppBackButton(),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Room ${s.room.code}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.heading,
                      ),
                    ),
                    if (!s.isOver && s.hasTurnTimer) ...[
                      CountdownText(
                        key: const Key('online_carrom_timer'),
                        deadlineMs: (s.state['turnDeadline'] as num).toInt(),
                      ),
                      const SizedBox(width: 8),
                    ],
                    OnlineConnectionBanner(session: s),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: _CarromSeatPill(
                        key: const Key('online_carrom_p1'),
                        name: st.player1.name,
                        tag: 'White',
                        score: st.player1.score,
                        coins: st.player1.pocketedCount,
                        isWhite: true,
                        active: !s.isOver && activeIdx == 0,
                        queenCovered: st.player1.hasCoveredQueen,
                        queenPending:
                            st.queenStatus == QueenStatus.pendingCover &&
                            st.queenPocketedBy == CarromPlayerId.player1,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _CarromSeatPill(
                        key: const Key('online_carrom_p2'),
                        name: st.player2.name,
                        tag: 'Black',
                        score: st.player2.score,
                        coins: st.player2.pocketedCount,
                        isWhite: false,
                        active: !s.isOver && activeIdx == 1,
                        queenCovered: st.player2.hasCoveredQueen,
                        queenPending:
                            st.queenStatus == QueenStatus.pendingCover &&
                            st.queenPocketedBy == CarromPlayerId.player2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: s.isOver
                        ? AppPalette.mint.withValues(alpha: 0.16)
                        : const Color(0xFF1E293B).withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: s.myTurn && !s.isOver
                          ? CarromColors.activeGlow
                          : Colors.white12,
                      width: 1.4,
                    ),
                  ),
                  child: Text(
                    _status(s),
                    key: const Key('online_carrom_status'),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyBold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  mine == 0
                      ? 'You are White (bottom baseline)'
                      : 'You are Black (top baseline)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final boardSize = math.min(
                        constraints.maxWidth,
                        constraints.maxHeight,
                      );
                      return Center(
                        child: CarromBoardWidget(
                          key: const Key('online_carrom_board'),
                          controller: _controller,
                          boardSize: boardSize,
                          blockInput: !canShoot,
                        ),
                      );
                    },
                  ),
                ),
                if (canShoot)
                  Row(
                    children: [
                      const Text(
                        'Slide:',
                        style: AppTextStyles.caption,
                      ),
                      Expanded(
                        child: Slider(
                          key: const Key('online_carrom_slider'),
                          value: st.strikerX.clamp(
                            CarromConfig.baselineMinX,
                            CarromConfig.baselineMaxX,
                          ),
                          min: CarromConfig.baselineMinX,
                          max: CarromConfig.baselineMaxX,
                          onChanged: (v) => _controller.setStrikerPosition(v),
                        ),
                      ),
                    ],
                  ),
                if (s.error != null)
                  Text(
                    s.error!,
                    key: const Key('online_carrom_error'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppPalette.danger,
                    ),
                  ),
                OnlineReactions(session: s),
                if (s.isOver && s.rematchLabel != null)
                  AppButton(
                    key: const Key('online_carrom_rematch'),
                    text: s.rematchLabel!,
                    width: double.infinity,
                    onPressed: s.rematch,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CarromSeatPill extends StatelessWidget {
  final String name;
  final String tag;
  final int score;
  final int coins;
  final bool isWhite;
  final bool active;
  final bool queenCovered;
  final bool queenPending;

  const _CarromSeatPill({
    super.key,
    required this.name,
    required this.tag,
    required this.score,
    required this.coins,
    required this.isWhite,
    required this.active,
    required this.queenCovered,
    required this.queenPending,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active
            ? const Color(0xFF1E293B)
            : const Color(0xFF0F172A).withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? CarromColors.activeGlow : Colors.white12,
          width: 1.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isWhite
                  ? CarromColors.whiteCoinBase
                  : CarromColors.blackCoinBase,
              border: Border.all(
                color: isWhite
                    ? CarromColors.whiteCoinRim
                    : CarromColors.blackCoinRim,
                width: 1.5,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$name · $tag',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '$score pts ($coins)${queenCovered ? ' 👑' : (queenPending ? ' ⏳' : '')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: active ? CarromColors.activeGlow : Colors.white70,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
