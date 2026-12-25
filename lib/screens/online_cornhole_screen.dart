import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../cornhole/cornhole_config.dart';
import '../cornhole/models/cornhole_models.dart';
import '../cornhole/physics/cornhole_physics.dart';
import '../cornhole/rendering/cornhole_board_painter.dart';
import '../network/network.dart';
import '../services/sound_service.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'online_reactions.dart';
import 'round_game_widgets.dart';

BagStatus _bagStatusFromWire(String? raw) {
  switch (raw) {
    case 'inHole':
      return BagStatus.inHole;
    case 'onBoard':
      return BagStatus.onBoard;
    default:
      return BagStatus.offBoard;
  }
}

List<CornholeBag> _bagsFromWire(List raw) => [
      for (final b in raw.cast<Map>())
        CornholeBag(
          id: (b['id'] as num).toInt(),
          owner: (b['owner'] as num?)?.toInt() == 1
              ? CornholePlayer.blue
              : CornholePlayer.red,
          position: Vector3(
            (b['x'] as num).toDouble(),
            (b['y'] as num).toDouble(),
            (b['z'] as num).toDouble(),
          ),
          status: _bagStatusFromWire(b['status'] as String?),
          rotation: (b['rotation'] as num?)?.toDouble() ?? 0.0,
        ),
    ];

/// Maps the server's Cornhole state JSON into a [CornholeMatchState] for
/// rendering via [CornholeBoardPainter].
CornholeMatchState cornholeStateFromServer(Map<String, dynamic> s) {
  final players = ((s['players'] as List?) ?? const []).cast<Map>();
  final scores = ((s['scores'] as List?) ?? const [0, 0]).cast<num>();
  final rem = ((s['bagsRemaining'] as List?) ?? const [4, 4]).cast<num>();
  final turnIdx = (s['turn'] as num?)?.toInt() ?? 0;
  final winnerId = s['winnerId'] as String?;
  final isDraw = s['draw'] == true;
  final isOver = winnerId != null || isDraw;

  CornholePlayer? winner;
  if (winnerId != null && players.isNotEmpty) {
    winner = winnerId == players[0]['userId']
        ? CornholePlayer.red
        : CornholePlayer.blue;
  }

  return CornholeMatchState(
    mode: CornholeGameMode.passAndPlay,
    currentRound: (s['round'] as num?)?.toInt() ?? 1,
    redTotalScore: scores.isNotEmpty ? scores[0].toInt() : 0,
    blueTotalScore: scores.length > 1 ? scores[1].toInt() : 0,
    activePlayer: turnIdx == 0 ? CornholePlayer.red : CornholePlayer.blue,
    activeBags: _bagsFromWire((s['bags'] as List?) ?? const []),
    redBagsRemaining: rem.isNotEmpty ? rem[0].toInt() : 0,
    blueBagsRemaining: rem.length > 1 ? rem[1].toInt() : 0,
    isRoundComplete: false,
    isMatchOver: isOver,
    matchWinner: winner,
    announcement: s['statusMessage'] as String?,
    windSpeedX: (s['windSpeedX'] as num?)?.toDouble() ?? 0.0,
    roundHistory: const [],
  );
}

/// Online 2-player Cornhole. Tosses are simulated deterministically on the
/// server with synchronized round wind and cancellation scoring; both clients
/// animate every throw smoothly at 60 FPS before snapping to server truth.
class OnlineCornholeScreen extends StatefulWidget {
  final Room room;
  final String myUserId;

  /// Injectable for tests; defaults to the live Socket.IO connection.
  final GameSocket? socket;

  const OnlineCornholeScreen({
    super.key,
    required this.room,
    required this.myUserId,
    this.socket,
  });

  @override
  State<OnlineCornholeScreen> createState() => _OnlineCornholeScreenState();
}

class _OnlineCornholeScreenState extends State<OnlineCornholeScreen>
    with SingleTickerProviderStateMixin {
  late final OnlineGameSession _session = OnlineGameSession(
    room: widget.room,
    myUserId: widget.myUserId,
    socket: widget.socket ?? SocketService(),
  );
  late CornholeMatchState _displayState = cornholeStateFromServer(_session.state);
  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  int _lastVersion = 0;
  int _lastShotSeq = 0;
  bool _replaying = false;
  bool _submittedLocal = false;
  int? _pendingShotFromVersion;

  Offset? _dragStart;
  Offset? _dragCurrent;
  Offset? _dragVector;
  bool _isAiming = false;

  String? _bannerText;
  Color _bannerColor = AppPalette.confetti;
  Timer? _bannerTimer;

  @override
  void initState() {
    super.initState();
    SoundService.instance.preloadGame('cornhole');
    SoundService.instance.play('cornhole_start');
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
    _bannerTimer?.cancel();
    SoundService.instance.stopAll();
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

  void _showBanner(String text, Color color) {
    _bannerTimer?.cancel();
    _bannerText = text;
    _bannerColor = color;
    _bannerTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) {
        setState(() => _bannerText = null);
      }
    });
  }

  void _handlePhysicsEvent(CornholePhysicsEvent event) {
    switch (event) {
      case CornholePhysicsEvent.airmailSink:
        SoundService.instance.play('cornhole_hole');
        _showBanner('Airmail! ✈️ +3', AppPalette.confetti);
        break;
      case CornholePhysicsEvent.holeSink:
        SoundService.instance.play('cornhole_hole');
        _showBanner('Hole! 🎯 +3', AppPalette.confetti);
        break;
      case CornholePhysicsEvent.boardImpact:
        SoundService.instance.playVariant('cornhole_thud', 4);
        _showBanner('On the board! 🪵 +1', AppPalette.sky);
        break;
      case CornholePhysicsEvent.grassLanding:
        SoundService.instance.playVariant('cornhole_thud', 4, volume: 0.65);
        _showBanner('Off the board 🌱', AppPalette.cream);
        break;
      case CornholePhysicsEvent.bagCollision:
        SoundService.instance.playVariant('cornhole_bump', 2);
        _showBanner('Bag Bump! 💥', AppPalette.sky);
        break;
      case CornholePhysicsEvent.bagKnockedOff:
        SoundService.instance.play('cornhole_slide');
        _showBanner('Knocked off! ❌', AppPalette.candy);
        break;
    }
  }

  void _onTick(Duration elapsed) {
    if (!mounted) return;
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt = (elapsed - _lastTick).inMicroseconds / 1000000.0;
    _lastTick = elapsed;
    final safeDt = dt.clamp(0.001, 0.033);

    final events = CornholePhysics.stepWithSubSteps(
      bags: _displayState.activeBags,
      dt: safeDt,
      windSpeedX: _displayState.windSpeedX,
      subSteps: 2,
    );
    for (final ev in events) {
      _handlePhysicsEvent(ev);
    }

    if (CornholePhysics.areAllBagsSettled(_displayState.activeBags)) {
      _stopTicker();
      _replaying = false;
      _submittedLocal = false;
      // Only snap to session state once the server's updated state for our
      // submitted throw has arrived; otherwise keep the landed bag visible
      // instead of snapping backward and replaying the same throw twice.
      if (_pendingShotFromVersion == null) {
        _syncFromServerState();
      }
    }

    setState(() {});
  }

  void _syncFromServerState() {
    _displayState = cornholeStateFromServer(_session.state);
    final lr = _session.state['lastRoundResult'] as Map?;
    if (_displayState.activeBags.isEmpty && lr != null && lr['summary'] != null) {
      _showBanner('${lr['summary']}', AppPalette.confetti);
    }
    if (_displayState.isMatchOver) {
      SoundService.instance.play(
        _session.winnerId == _session.myUserId ? 'cornhole_win' : 'cornhole_lose',
      );
    }
  }

  void _onSessionChanged() {
    if (!mounted) return;
    final s = _session;
    if (s.version == _lastVersion) {
      if (_pendingShotFromVersion != null && !s.busy && s.error != null) {
        _pendingShotFromVersion = null;
        if (!_submittedLocal) {
          _syncFromServerState();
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
          !CornholePhysics.areAllBagsSettled(_displayState.activeBags)) {
        setState(() {});
        return;
      }
      _stopTicker();
      _replaying = false;
      _submittedLocal = false;
      _syncFromServerState();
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
        !CornholePhysics.areAllBagsSettled(_displayState.activeBags)) {
      setState(() {});
      return;
    }

    _stopTicker();
    _replaying = false;
    _submittedLocal = false;
    _pendingShotFromVersion = null;
    _syncFromServerState();
    setState(() {});
  }

  void _replayShot(Map lastShot) {
    final bagsBefore = _bagsFromWire((lastShot['bagsBefore'] as List?) ?? const []);
    final shooterIdx = (lastShot['shooterIndex'] as num?)?.toInt() ?? 0;
    final bagId = (lastShot['bagId'] as num?)?.toInt() ?? (bagsBefore.length + 1);
    final vx = (lastShot['vx'] as num?)?.toDouble() ?? 0.0;
    final vy = (lastShot['vy'] as num?)?.toDouble() ?? 350.0;
    final vz = (lastShot['vz'] as num?)?.toDouble() ?? 200.0;
    final windX = (lastShot['windSpeedX'] as num?)?.toDouble() ?? 0.0;
    final roundBefore = (lastShot['roundBefore'] as num?)?.toInt() ?? _displayState.currentRound;

    final vel = Vector3(vx, vy, vz);
    SoundService.instance.playIntensity(
      'cornhole_whoosh',
      (vel.length / 18.0).clamp(0.0, 1.0),
    );

    final owner = shooterIdx == 0 ? CornholePlayer.red : CornholePlayer.blue;
    bagsBefore.add(
      CornholeBag(
        id: bagId,
        owner: owner,
        position: const Vector3(
          0,
          -CornholeConfig.throwDistance,
          CornholeConfig.releaseHeight,
        ),
        velocity: vel,
        status: BagStatus.flying,
        isAirmail: true,
      ),
    );

    _replaying = true;
    _displayState = _displayState.copyWith(
      currentRound: roundBefore,
      windSpeedX: windX,
      activeBags: bagsBefore,
    );
    _startTicker();
    setState(() {});
  }

  void _handlePanStart(DragStartDetails details) {
    if (!_canThrow) return;
    _dragStart = details.localPosition;
    _dragCurrent = details.localPosition;
    _dragVector = null;
    _isAiming = true;
    setState(() {});
  }

  void _handlePanUpdate(DragUpdateDetails details) {
    if (!_isAiming || _dragStart == null) return;
    _dragCurrent = details.localPosition;
    final delta = _dragCurrent! - _dragStart!;
    _dragVector = delta.dy < 0 ? delta : Offset(delta.dx, -delta.dy);
    setState(() {});
  }

  void _handlePanEnd(DragEndDetails details) {
    if (!_isAiming || _dragStart == null || _dragCurrent == null) {
      _resetDrag();
      return;
    }

    final rawDelta = _dragCurrent! - _dragStart!;
    _resetDrag();

    final swipeVector =
        rawDelta.dy < 0 ? rawDelta : Offset(rawDelta.dx, -rawDelta.dy);
    if (swipeVector.distance < CornholeConfig.minDragDistance) return;

    final dist = swipeVector.distance.clamp(
      CornholeConfig.minDragDistance,
      CornholeConfig.maxDragDistance,
    );
    final distFraction = (dist - CornholeConfig.minDragDistance) /
        (CornholeConfig.maxDragDistance - CornholeConfig.minDragDistance);
    final flingSpeed = details.velocity.pixelsPerSecond.distance;
    final flingFraction = (flingSpeed / 1800.0).clamp(0.0, 1.0);
    final powerFraction =
        (distFraction * 0.65 + flingFraction * 0.35).clamp(0.15, 1.0);
    final aimYaw = (swipeVector.dx / 85.0).clamp(-0.35, 0.35);

    final speed = CornholeConfig.minLaunchSpeed +
        powerFraction *
            (CornholeConfig.maxLaunchSpeed - CornholeConfig.minLaunchSpeed);
    final vel = Vector3(
      speed * math.sin(aimYaw),
      speed * math.cos(CornholeConfig.basePitchAngle),
      speed * math.sin(CornholeConfig.basePitchAngle),
    );

    SoundService.instance.playIntensity(
      'cornhole_whoosh',
      (vel.length / 18.0).clamp(0.0, 1.0),
    );

    final shooterIdx = (_session.state['turn'] as num?)?.toInt() ?? 0;
    final owner = shooterIdx == 0 ? CornholePlayer.red : CornholePlayer.blue;
    final updated = List<CornholeBag>.from(_displayState.activeBags)
      ..add(
        CornholeBag(
          id: _displayState.activeBags.length + 1,
          owner: owner,
          position: const Vector3(
            0,
            -CornholeConfig.throwDistance,
            CornholeConfig.releaseHeight,
          ),
          velocity: vel,
          status: BagStatus.flying,
          isAirmail: true,
        ),
      );

    _pendingShotFromVersion = _session.version;
    _submittedLocal = true;
    _displayState = _displayState.copyWith(activeBags: updated);
    _startTicker();
    _session.act({
      'aimYaw': aimYaw,
      'power': powerFraction,
    });
    setState(() {});
  }

  void _resetDrag() {
    _isAiming = false;
    _dragStart = null;
    _dragCurrent = null;
    _dragVector = null;
    setState(() {});
  }

  bool get _canThrow =>
      _session.myTurn &&
      !_session.isOver &&
      !_session.busy &&
      !_replaying &&
      !_submittedLocal &&
      _pendingShotFromVersion == null &&
      CornholePhysics.areAllBagsSettled(_displayState.activeBags);

  String _status(OnlineGameSession s) {
    if (s.winnerId != null) {
      return s.winnerId == s.myUserId
          ? 'You win!'
          : '${s.nameOf(s.winnerId)} wins!';
    }
    if (s.isDraw) return "It's a tie!";
    if (_replaying || _submittedLocal || _pendingShotFromVersion != null) {
      return 'Bag in flight...';
    }
    final msg = '${s.state['statusMessage'] ?? ''}';
    final turnPrefix = s.myTurn ? 'Your throw' : "${s.nameOf(s.currentUserId)}'s throw";
    return msg.isEmpty ? turnPrefix : '$turnPrefix · $msg';
  }

  @override
  Widget build(BuildContext context) {
    final s = _session;
    final p0Id = s.players.isNotEmpty ? s.players[0]['userId'] as String? : null;
    final p1Id = s.players.length > 1 ? s.players[1]['userId'] as String? : null;
    final p1Name = p0Id == s.myUserId ? 'You (Red)' : '${s.nameOf(p0Id)} (Red)';
    final p2Name = p1Id == s.myUserId ? 'You (Blue)' : '${s.nameOf(p1Id)} (Blue)';
    final wind = _displayState.windSpeedX;
    final windAbs = wind.abs();
    final windLabel = windAbs < 0.5
        ? 'Calm'
        : '${windAbs.toStringAsFixed(1)} ${wind > 0 ? 'E' : 'W'}';

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppPalette.backgroundGradient,
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('online_cornhole_canvas'),
                  behavior: HitTestBehavior.opaque,
                  onPanStart: _handlePanStart,
                  onPanUpdate: _handlePanUpdate,
                  onPanEnd: _handlePanEnd,
                  child: CustomPaint(
                    painter: CornholeBoardPainter(
                      matchState: _displayState,
                      dragVector: _dragVector,
                      isAiming: _isAiming,
                      activePlayer: _displayState.activePlayer,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 6,
                left: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  decoration: BoxDecoration(
                    color: AppPalette.panel.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppPalette.glassBorder, width: 1.2),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const AppBackButton(),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Room ${s.room.code} · R${_displayState.currentRound}/${CornholeConfig.maxRounds}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodyBold,
                            ),
                          ),
                          Container(
                            key: const Key('online_cornhole_wind'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppPalette.backgroundElevated,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '💨 $windLabel',
                              style: AppTextStyles.caption.copyWith(fontSize: 10),
                            ),
                          ),
                          if (!s.isOver && s.hasTurnTimer) ...[
                            const SizedBox(width: 6),
                            CountdownText(
                              key: const Key('online_cornhole_timer'),
                              deadlineMs: (s.state['turnDeadline'] as num).toInt(),
                            ),
                          ],
                          const SizedBox(width: 6),
                          OnlineConnectionBanner(session: s),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: _SeatScorePill(
                              key: const Key('online_cornhole_p1'),
                              name: p1Name,
                              score: _displayState.redTotalScore,
                              bagsLeft: _displayState.redBagsRemaining,
                              color: CornholePlayer.red.color,
                              lightColor: CornholePlayer.red.lightColor,
                              active: !s.isOver &&
                                  _displayState.activePlayer == CornholePlayer.red,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _SeatScorePill(
                              key: const Key('online_cornhole_p2'),
                              name: p2Name,
                              score: _displayState.blueTotalScore,
                              bagsLeft: _displayState.blueBagsRemaining,
                              color: CornholePlayer.blue.color,
                              lightColor: CornholePlayer.blue.lightColor,
                              active: !s.isOver &&
                                  _displayState.activePlayer == CornholePlayer.blue,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (_bannerText != null)
                Positioned(
                  top: 146,
                  left: 20,
                  right: 20,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: _bannerColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppPalette.ink, width: 1.8),
                      ),
                      child: Text(
                        _bannerText!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyBold.copyWith(color: AppPalette.ink),
                      ),
                    ),
                  ),
                ),
              Positioned(
                bottom: 8,
                left: 12,
                right: 12,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppPalette.panel.withValues(alpha: 0.90),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: s.myTurn && !s.isOver
                              ? AppPalette.confetti
                              : AppPalette.glassBorder,
                        ),
                      ),
                      child: Text(
                        _status(s),
                        key: const Key('online_cornhole_status'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyBold,
                      ),
                    ),
                    if (s.error != null)
                      Text(
                        s.error!,
                        key: const Key('online_cornhole_error'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: AppPalette.danger,
                        ),
                      ),
                    OnlineReactions(session: s),
                    if (s.isOver && s.rematchLabel != null)
                      AppButton(
                        key: const Key('online_cornhole_rematch'),
                        text: s.rematchLabel!,
                        width: double.infinity,
                        onPressed: s.rematch,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SeatScorePill extends StatelessWidget {
  final String name;
  final int score;
  final int bagsLeft;
  final Color color;
  final Color lightColor;
  final bool active;

  const _SeatScorePill({
    super.key,
    required this.name,
    required this.score,
    required this.bagsLeft,
    required this.color,
    required this.lightColor,
    required this.active,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: active
            ? color.withValues(alpha: 0.22)
            : AppPalette.backgroundElevated.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? lightColor : Colors.white12,
          width: active ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: lightColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Row(
                  children: List.generate(CornholeConfig.bagsPerPlayerPerRound, (i) {
                    final has = i < bagsLeft;
                    return Container(
                      margin: const EdgeInsets.only(right: 3, top: 2),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: has ? color : color.withValues(alpha: 0.2),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
          Text(
            '$score',
            style: AppTextStyles.heading.copyWith(fontSize: 18),
          ),
        ],
      ),
    );
  }
}
