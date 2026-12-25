import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../network/network.dart';
import '../pen_fight/pen_fight_board_widget.dart';
import '../pen_fight/pen_fight_config.dart';
import '../pen_fight/pen_fight_controller.dart';
import '../pen_fight/pen_fight_models.dart';
import '../pen_fight/pen_fight_player_card.dart';
import '../pen_fight/pen_fight_theme.dart';
import '../pen_fight/pen_fight_vec2.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'online_reactions.dart';
import 'round_game_widgets.dart';

PenType penTypeFromWire(String? raw) {
  switch (raw) {
    case 'heavy':
      return PenType.heavy;
    case 'slim':
      return PenType.slim;
    default:
      return PenType.balanced;
  }
}

PenType nextPenType(PenType current) {
  switch (current) {
    case PenType.balanced:
      return PenType.heavy;
    case PenType.heavy:
      return PenType.slim;
    case PenType.slim:
      return PenType.balanced;
  }
}

void applyPenFromWire(Pen pen, Map raw) {
  final kind = penTypeFromWire(raw['type'] as String?);
  final x = (raw['x'] as num?)?.toDouble() ?? pen.position.x;
  final y = (raw['y'] as num?)?.toDouble() ?? pen.position.y;
  final angle = (raw['angle'] as num?)?.toDouble() ?? pen.angle;
  pen.reset(newPosition: PenFightVec2(x, y), newAngle: angle, newType: kind);
  final off = raw['isOffTable'] == true;
  pen.isOffTable = off;
  pen.fallProgress = off ? 1.0 : 0.0;
}

/// Syncs a [PenFightController] snapshot from the server's Pen Fight state map.
PenFightController penFightControllerFromServer(
  Map<String, dynamic> s, {
  String p1Name = 'Player 1',
  String p2Name = 'Player 2',
  PenFightController? target,
}) {
  final pens = ((s['pens'] as List?) ?? const []).cast<Map>();
  final scores = ((s['scores'] as List?) ?? const [0, 0]).cast<num>();
  final p1Kind = pens.isNotEmpty ? penTypeFromWire(pens[0]['type'] as String?) : PenType.balanced;
  final p2Kind = pens.length > 1 ? penTypeFromWire(pens[1]['type'] as String?) : PenType.balanced;

  final ctrl = target ??
      PenFightController(
        player1Name: p1Name,
        player2Name: p2Name,
        p1Type: p1Kind,
        p2Type: p2Kind,
      );

  ctrl.currentRound = (s['round'] as num?)?.toInt() ?? 1;
  ctrl.player1Score = scores.isNotEmpty ? scores[0].toInt() : 0;
  ctrl.player2Score = scores.length > 1 ? scores[1].toInt() : 0;
  final turnIdx = (s['turn'] as num?)?.toInt() ?? 0;
  ctrl.currentTurn =
      turnIdx == 0 ? PenFightPlayerId.player1 : PenFightPlayerId.player2;
  ctrl.currentAim = null;
  ctrl.motionTimer = 0.0;

  if (pens.isNotEmpty) applyPenFromWire(ctrl.pen1, pens[0]);
  if (pens.length > 1) applyPenFromWire(ctrl.pen2, pens[1]);

  final players = ((s['players'] as List?) ?? const []).cast<Map>();
  final winnerId = s['winnerId'] as String?;
  final isDraw = s['draw'] == true;
  if (winnerId != null || isDraw) {
    ctrl.phase = PenFightPhase.gameOver;
    if (winnerId != null && players.isNotEmpty) {
      ctrl.matchWinner = winnerId == players[0]['userId']
          ? PenFightPlayerId.player1
          : PenFightPlayerId.player2;
    } else {
      ctrl.matchWinner = null;
    }
  } else {
    ctrl.phase = PenFightPhase.aiming;
    ctrl.matchWinner = null;
  }

  ctrl.statusMessage = '${s['statusMessage'] ?? ''}';
  return ctrl;
}

/// Online 2-player Pen Fight (Best of 3 rounds, switching Classic & Hole tables).
/// Flick shots are simulated deterministically on the server; both players animate
/// each shot at 60 FPS and snap cleanly to the server's authoritative state on rest.
class OnlinePenFightScreen extends StatefulWidget {
  final Room room;
  final String myUserId;

  /// Injectable for tests; defaults to the live Socket.IO connection.
  final GameSocket? socket;

  const OnlinePenFightScreen({
    super.key,
    required this.room,
    required this.myUserId,
    this.socket,
  });

  @override
  State<OnlinePenFightScreen> createState() => _OnlinePenFightScreenState();
}

class _OnlinePenFightScreenState extends State<OnlinePenFightScreen>
    with SingleTickerProviderStateMixin {
  late final OnlineGameSession _session = OnlineGameSession(
    room: widget.room,
    myUserId: widget.myUserId,
    socket: widget.socket ?? SocketService(),
  );
  late final PenFightController _controller = _createInitialController();
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  int _lastVersion = 0;
  int _lastShotSeq = 0;
  bool _replaying = false;
  bool _submittedLocal = false;
  int? _pendingShotFromVersion;

  PenFightController _createInitialController() {
    final s = _session;
    final p0Id = s.players.isNotEmpty ? s.players[0]['userId'] as String? : null;
    final p1Id = s.players.length > 1 ? s.players[1]['userId'] as String? : null;
    return penFightControllerFromServer(
      s.state,
      p1Name: p0Id == s.myUserId ? 'You' : s.nameOf(p0Id),
      p2Name: p1Id == s.myUserId ? 'You' : s.nameOf(p1Id),
    );
  }

  @override
  void initState() {
    super.initState();
    _lastVersion = _session.version;
    final shot = _session.state['lastShot'] as Map?;
    _lastShotSeq = (shot?['shotSeq'] as num?)?.toInt() ?? 0;

    _ticker = createTicker(_onTick);
    _session.addListener(_onSessionChanged);
  }

  @override
  void dispose() {
    _session.removeListener(_onSessionChanged);
    _ticker.dispose();
    _session.dispose();
    super.dispose();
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

  void _syncFromSession() {
    penFightControllerFromServer(_session.state, target: _controller);
  }

  String _status(OnlineGameSession s) {
    if (s.winnerId != null) {
      return s.winnerId == s.myUserId
          ? 'You win the match!'
          : '${s.nameOf(s.winnerId)} wins the match!';
    }
    if (s.isDraw) return "It's a draw!";
    if (_replaying || _submittedLocal || _pendingShotFromVersion != null) {
      return 'Shot in motion...';
    }
    final msg = '${s.state['statusMessage'] ?? ''}';
    final turnPrefix = s.myTurn ? 'Your turn' : "${s.nameOf(s.currentUserId)}'s turn";
    return msg.isEmpty ? turnPrefix : '$turnPrefix · $msg';
  }

  void _onShotFlicked() {
    if (!mounted) return;
    if (!_session.myTurn || _session.isOver || _submittedLocal) return;

    final shooter = _controller.lastShooter ?? _controller.currentTurn;
    final pen = shooter == PenFightPlayerId.player1 ? _controller.pen1 : _controller.pen2;
    final vel = pen.velocity;
    final speed = vel.length;
    if (speed <= 1e-6) return;

    final dir = vel.normalized();
    final power = (speed / pen.type.powerCap).clamp(0.05, 1.0);
    _pendingShotFromVersion = _session.version;
    _submittedLocal = true;
    _startTicker();
    _session.act({
      'dx': dir.x,
      'dy': dir.y,
      'power': power,
    });
    setState(() {});
  }

  void _onTick(Duration elapsed) {
    if (!mounted) return;
    final dt = (_lastTick == Duration.zero)
        ? PenFightConfig.fixedTimestep
        : (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    final safeDt = math.min(math.max(dt, 0.001), 0.05);

    if (_controller.phase == PenFightPhase.moving ||
        _controller.phase == PenFightPhase.falling) {
      _controller.step(safeDt);
      if (_controller.phase != PenFightPhase.moving &&
          _controller.phase != PenFightPhase.falling) {
        _stopTicker();
        _replaying = false;
        _submittedLocal = false;
        // Only snap to session state once the server's updated state for our
        // submitted shot has arrived; otherwise keep the landed frame visible
        // instead of snapping backward and replaying twice.
        if (_pendingShotFromVersion == null) {
          _syncFromSession();
        }
      }
      setState(() {});
    } else {
      _stopTicker();
    }
  }

  void _onSessionChanged() {
    if (!mounted) return;
    final s = _session;
    if (s.version == _lastVersion) {
      if (_pendingShotFromVersion != null && !s.busy && s.error != null) {
        _pendingShotFromVersion = null;
        if (!_submittedLocal) {
          _syncFromSession();
        }
      }
      setState(() {});
      return;
    }

    _lastVersion = s.version;
    final lastShot = s.state['lastShot'] as Map?;
    final shotSeq = (lastShot?['shotSeq'] as num?)?.toInt() ?? 0;
    final mine = s.indexOf(s.myUserId);
    final shotByMe =
        lastShot != null && (lastShot['shooterIndex'] as num?)?.toInt() == mine;
    final isOwnAck = _pendingShotFromVersion != null &&
        s.version > _pendingShotFromVersion! &&
        shotByMe;

    if (isOwnAck) {
      _pendingShotFromVersion = null;
      _lastShotSeq = shotSeq;
      if (_submittedLocal &&
          (_controller.phase == PenFightPhase.moving ||
              _controller.phase == PenFightPhase.falling)) {
        setState(() {});
        return;
      }
      _stopTicker();
      _replaying = false;
      _submittedLocal = false;
      _syncFromSession();
      setState(() {});
      return;
    }

    if (!_replaying &&
        !_submittedLocal &&
        lastShot != null &&
        shotSeq > _lastShotSeq &&
        !shotByMe) {
      _pendingShotFromVersion = null;
      _lastShotSeq = shotSeq;
      _replayShot(lastShot);
      return;
    }

    _lastShotSeq = shotSeq;
    if (_submittedLocal &&
        (_controller.phase == PenFightPhase.moving ||
            _controller.phase == PenFightPhase.falling)) {
      setState(() {});
      return;
    }

    _stopTicker();
    _replaying = false;
    _submittedLocal = false;
    _pendingShotFromVersion = null;
    _syncFromSession();
    setState(() {});
  }

  void _replayShot(Map lastShot) {
    final pensBefore = ((lastShot['pensBefore'] as List?) ?? const []).cast<Map>();
    final roundBefore = (lastShot['roundBefore'] as num?)?.toInt() ?? 1;
    final shooterIdx = (lastShot['shooterIndex'] as num?)?.toInt() ?? 0;
    final vx = (lastShot['vx'] as num?)?.toDouble() ?? 0.0;
    final vy = (lastShot['vy'] as num?)?.toDouble() ?? 0.0;

    _controller.currentRound = roundBefore;
    _controller.phase = PenFightPhase.aiming;
    _controller.currentAim = null;
    if (pensBefore.isNotEmpty) applyPenFromWire(_controller.pen1, pensBefore[0]);
    if (pensBefore.length > 1) applyPenFromWire(_controller.pen2, pensBefore[1]);

    final shooter = shooterIdx == 0 ? PenFightPlayerId.player1 : PenFightPlayerId.player2;
    _controller.currentTurn = shooter;
    _replaying = true;
    _controller.applyFlick(shooter, PenFightVec2(vx, vy));
    _startTicker();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final mine = s.indexOf(s.myUserId);
    final activeIdx = (s.state['turn'] as num?)?.toInt() ?? 0;
    final canShoot = s.myTurn &&
        !s.isOver &&
        !s.busy &&
        !_replaying &&
        !_submittedLocal &&
        _pendingShotFromVersion == null &&
        _controller.phase == PenFightPhase.aiming;
    final canPickPen = !s.isOver &&
        !s.busy &&
        s.state['lastShot'] == null &&
        !_replaying &&
        !_submittedLocal &&
        _pendingShotFromVersion == null;

    final p1Card = PenFightPlayerCard(
      key: const Key('online_pen_fight_p1'),
      id: PenFightPlayerId.player1,
      name: _controller.player1Name,
      penType: _controller.pen1.type,
      isCpu: false,
      isCurrentTurn: !s.isOver && activeIdx == 0,
      score: _controller.player1Score,
    );
    final p2Card = PenFightPlayerCard(
      key: const Key('online_pen_fight_p2'),
      id: PenFightPlayerId.player2,
      name: _controller.player2Name,
      penType: _controller.pen2.type,
      isCpu: false,
      isCurrentTurn: !s.isOver && activeIdx == 1,
      score: _controller.player2Score,
    );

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
                        key: const Key('online_pen_fight_timer'),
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
                      child: canPickPen && mine == 0
                          ? InkWell(
                              key: const Key('online_pen_fight_pick_p1'),
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => s.act({
                                'penType': nextPenType(_controller.pen1.type).name,
                              }),
                              child: p1Card,
                            )
                          : p1Card,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: canPickPen && mine == 1
                          ? InkWell(
                              key: const Key('online_pen_fight_pick_p2'),
                              borderRadius: BorderRadius.circular(14),
                              onTap: () => s.act({
                                'penType': nextPenType(_controller.pen2.type).name,
                              }),
                              child: p2Card,
                            )
                          : p2Card,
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
                          ? PenFightTheme.accentLight
                          : Colors.white12,
                      width: 1.4,
                    ),
                  ),
                  child: Text(
                    'Round ${_controller.currentRound} · ${_controller.currentTableType.displayName} · ${_status(s)}',
                    key: const Key('online_pen_fight_status'),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodyBold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  canPickPen
                      ? 'You are ${mine == 0 ? 'Bottom' : 'Top'} pen · Tap your card to swap pen style'
                      : 'You are ${mine == 0 ? 'Bottom' : 'Top'} pen · Best of 3 rounds',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: IgnorePointer(
                    ignoring: !canShoot,
                    child: PenFightBoardWidget(
                      key: const Key('online_pen_fight_board'),
                      controller: _controller,
                      onShotFlicked: _onShotFlicked,
                    ),
                  ),
                ),
                if (s.error != null)
                  Text(
                    s.error!,
                    key: const Key('online_pen_fight_error'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption.copyWith(
                      color: AppPalette.danger,
                    ),
                  ),
                OnlineReactions(session: s),
                if (s.isOver && s.rematchLabel != null)
                  AppButton(
                    key: const Key('online_pen_fight_rematch'),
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
