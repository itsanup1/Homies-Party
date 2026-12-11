import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../battleship/battleship_board.dart';
import '../battleship/battleship_board_widget.dart';
import '../battleship/battleship_colors.dart';
import '../battleship/battleship_computer_player.dart';
import '../battleship/battleship_config.dart';
import '../battleship/battleship_models.dart';
import '../battleship/battleship_player_card.dart';
import '../network/network.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import 'online_reactions.dart';
import 'round_game_widgets.dart';

ShipType? _shipTypeFromString(String? raw) {
  for (final t in ShipType.values) {
    if (t.name == raw) return t;
  }
  return null;
}

PlacedShip? _shipFromJson(Map raw) {
  final type = _shipTypeFromString(raw['type'] as String?);
  final row = (raw['row'] as num?)?.toInt();
  final col = (raw['col'] as num?)?.toInt();
  final orientation = raw['orientation'] == 'vertical'
      ? ShipOrientation.vertical
      : ShipOrientation.horizontal;
  if (type == null || row == null || col == null) return null;
  return PlacedShip(
    type: type,
    bow: Coordinate(row, col),
    orientation: orientation,
  );
}

/// Converts the viewer's projected server Battleship state into drawable
/// [BattleshipBoard] and radar shot models without exposing hidden enemy ships.
({
  BattleshipBoard myBoard,
  BattleshipBoard opponentSummaryBoard,
  Map<Coordinate, CellShotStatus> targetShots,
  List<PlacedShip> sunkEnemyShips,
})
battleshipStateFromServer(
  Map<String, dynamic> state,
  String myUserId,
  String opponentUserId,
) {
  final myBoard = BattleshipBoard();
  for (final raw in (state['myFleet'] as List? ?? const []).whereType<Map>()) {
    final ship = _shipFromJson(raw);
    if (ship != null) {
      myBoard.placeShip(ship.type, ship.bow, ship.orientation);
    }
  }

  final shotsMap = state['shots'] as Map? ?? const {};
  for (final raw in (shotsMap[myUserId] as List? ?? const []).whereType<Map>()) {
    final row = (raw['row'] as num?)?.toInt();
    final col = (raw['col'] as num?)?.toInt();
    if (row == null || col == null) continue;
    final c = Coordinate(row, col);
    if (c.isValid && !myBoard.hasBeenShot(c)) {
      myBoard.receiveShot(c);
    }
  }

  final targetShots = <Coordinate, CellShotStatus>{};
  for (final raw
      in (shotsMap[opponentUserId] as List? ?? const []).whereType<Map>()) {
    final row = (raw['row'] as num?)?.toInt();
    final col = (raw['col'] as num?)?.toInt();
    if (row == null || col == null) continue;
    final c = Coordinate(row, col);
    if (c.isValid) {
      targetShots[c] = raw['hit'] == true
          ? CellShotStatus.hit
          : CellShotStatus.miss;
    }
  }

  final sunkMap = state['sunkShips'] as Map? ?? const {};
  final sunkEnemyShips = <PlacedShip>[];
  final opponentSummaryBoard = BattleshipBoard();
  for (final raw
      in (sunkMap[opponentUserId] as List? ?? const []).whereType<Map>()) {
    final ship = _shipFromJson(raw);
    if (ship != null) {
      sunkEnemyShips.add(ship);
      opponentSummaryBoard.placeShip(ship.type, ship.bow, ship.orientation);
      for (final c in ship.coordinates) {
        if (!opponentSummaryBoard.hasBeenShot(c)) {
          opponentSummaryBoard.receiveShot(c);
        }
      }
    }
  }

  return (
    myBoard: myBoard,
    opponentSummaryBoard: opponentSummaryBoard,
    targetShots: targetShots,
    sunkEnemyShips: sunkEnemyShips,
  );
}

/// Online 2-player Battleship. Fleet placement runs simultaneously with strict
/// server-side per-player secret projection, followed by turn-based naval duel.
class OnlineBattleshipScreen extends StatefulWidget {
  final Room room;
  final String myUserId;

  /// Injectable for tests; defaults to the real connection.
  final GameSocket? socket;
  final bool enableMissileAnimation;

  const OnlineBattleshipScreen({
    super.key,
    required this.room,
    required this.myUserId,
    this.socket,
    this.enableMissileAnimation = true,
  });

  @override
  State<OnlineBattleshipScreen> createState() => _OnlineBattleshipScreenState();
}

class _OnlineBattleshipScreenState extends State<OnlineBattleshipScreen> {
  late final OnlineGameSession _session = OnlineGameSession(
    room: widget.room,
    myUserId: widget.myUserId,
    socket: widget.socket ?? SocketService(),
  );

  final BattleshipBoard _draftBoard = BattleshipBoard();
  ShipType _selectedShip = ShipType.battleship;
  ShipOrientation _orientation = ShipOrientation.horizontal;
  int _placementResetVersion = -1;

  int? _lastAnimatedVersion;
  Coordinate? _animTarget;
  String? _animTargetOwnerId;
  Timer? _animTimer;

  @override
  void initState() {
    super.initState();
    _lastAnimatedVersion = _session.version;
    _session.addListener(_onSessionChange);
  }

  @override
  void dispose() {
    _animTimer?.cancel();
    _session.removeListener(_onSessionChange);
    _session.dispose();
    super.dispose();
  }

  void _onSessionChange() {
    final s = _session;
    if (s.state['phase'] == 'placement' &&
        (s.state['placed'] as Map?)?[s.myUserId] != true &&
        _placementResetVersion != s.version &&
        s.version > 0 &&
        s.state['lastShot'] == null) {
      // Fresh match (e.g. rematch): clear previous fleet draft.
      _draftBoard.clear();
      _selectedShip = ShipType.battleship;
      _orientation = ShipOrientation.horizontal;
      _placementResetVersion = s.version;
    }

    if (widget.enableMissileAnimation &&
        s.version != _lastAnimatedVersion &&
        s.state['lastShot'] is Map) {
      _lastAnimatedVersion = s.version;
      final last = s.state['lastShot'] as Map;
      final row = (last['row'] as num?)?.toInt();
      final col = (last['col'] as num?)?.toInt();
      final targetId = last['targetId'] as String?;
      if (row != null && col != null && targetId != null) {
        _animTimer?.cancel();
        _animTarget = Coordinate(row, col);
        _animTargetOwnerId = targetId;
        _animTimer = Timer(
          Duration(milliseconds: BattleshipConfig.missileAnimationDurationMs),
          () {
            if (!mounted) return;
            setState(() {
              _animTarget = null;
              _animTargetOwnerId = null;
            });
          },
        );
      }
    }
  }

  String _opponentId(OnlineGameSession s) {
    for (final p in s.players) {
      final id = p['userId'] as String?;
      if (id != null && id != s.myUserId) return id;
    }
    return '';
  }

  void _placeDraftShip(Coordinate bow) {
    final ok = _draftBoard.placeShip(_selectedShip, bow, _orientation);
    if (!ok) return;
    setState(() {
      final unplaced = ShipType.values
          .where((t) => !_draftBoard.ships.containsKey(t))
          .toList();
      if (unplaced.isNotEmpty) {
        _selectedShip = unplaced.first;
      }
    });
  }

  Future<void> _lockFleet() async {
    if (!_draftBoard.isFleetComplete) return;
    final fleetJson = [
      for (final ship in _draftBoard.placedShips)
        {
          'type': ship.type.name,
          'row': ship.bow.row,
          'col': ship.bow.col,
          'orientation': ship.orientation.name,
        },
    ];
    await _session.act({'fleet': fleetJson});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: BattleshipColors.backgroundBottom,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              BattleshipColors.backgroundTop,
              BattleshipColors.backgroundBottom,
            ],
          ),
        ),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: _session,
            builder: (context, _) {
              final s = _session;
              final opponentId = _opponentId(s);
              final phase = s.state['phase'] as String? ?? 'battle';
              final placedMap = s.state['placed'] as Map? ?? const {};
              final iPlaced = placedMap[s.myUserId] == true;

              return LayoutBuilder(
                builder: (context, constraints) {
                  return Column(
                    children: [
                      _buildTopBar(s),
                      Expanded(
                        child: phase == 'placement' && !s.isOver
                            ? (iPlaced
                                  ? _buildWaitingView(
                                      s,
                                      opponentId,
                                      constraints,
                                    )
                                  : _buildPlacementView(s, constraints))
                            : _buildBattleView(s, opponentId, constraints),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(OnlineGameSession s) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
      child: Row(
        children: [
          const AppBackButton(),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Battleship · ${s.room.code}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.4,
              ),
            ),
          ),
          OnlineConnectionBanner(session: s),
          if (!s.isOver && s.hasTurnTimer) ...[
            const SizedBox(width: 6),
            CountdownText(
              key: const Key('battleship_online_timer'),
              deadlineMs: (s.state['turnDeadline'] as num).toInt(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPlacementView(
    OnlineGameSession s,
    BoxConstraints constraints,
  ) {
    final maxAvailableHeight = constraints.maxHeight - 220;
    final boardSize = math
        .min(constraints.maxWidth - 28, maxAvailableHeight)
        .clamp(200.0, 340.0);

    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Place Your Fleet',
                  key: Key('battleship_online_phase'),
                  style: TextStyle(
                    color: BattleshipColors.player1Color,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: BattleshipColors.surfaceCard,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: BattleshipColors.surfaceCardBorder),
                ),
                child: Text(
                  '${_draftBoard.placedShipCount} / ${BattleshipConfig.totalShips} Placed',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            alignment: WrapAlignment.center,
            children: [
              for (final ship in ShipType.values)
                _buildShipChip(ship, _draftBoard.ships.containsKey(ship)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('battleship_online_rotate'),
                  icon: Icon(
                    _orientation == ShipOrientation.horizontal
                        ? Icons.swap_horiz_rounded
                        : Icons.swap_vert_rounded,
                    size: 15,
                    color: BattleshipColors.accentCyan,
                  ),
                  label: Text(
                    _orientation == ShipOrientation.horizontal
                        ? 'Rotate (H)'
                        : 'Rotate (V)',
                    style: const TextStyle(
                      fontSize: 11,
                      color: BattleshipColors.accentCyan,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    side: BorderSide(
                      color: BattleshipColors.accentCyan.withValues(alpha: 0.5),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => setState(() {
                    _orientation = _orientation.rotated;
                  }),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('battleship_online_random'),
                  icon: const Icon(
                    Icons.shuffle_rounded,
                    size: 15,
                    color: Colors.white70,
                  ),
                  label: const Text(
                    'Random',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => setState(() {
                    BattleshipComputerPlayer.placeRandomFleet(_draftBoard);
                  }),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('battleship_online_reset'),
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    size: 15,
                    color: Colors.white70,
                  ),
                  label: const Text(
                    'Reset',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    side: const BorderSide(color: Colors.white24),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => setState(() {
                    _draftBoard.clearShips();
                    _selectedShip = ShipType.battleship;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Center(
            child: BattleshipBoardWidget(
              boardSize: boardSize,
              isTargetGrid: false,
              ownBoard: _draftBoard,
              onCellTap: _placeDraftShip,
            ),
          ),
          if (s.error != null) ...[
            const SizedBox(height: 8),
            Text(
              s.error!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: BattleshipColors.hitColor),
            ),
          ],
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton(
              key: const Key('battleship_lock_fleet'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _draftBoard.isFleetComplete
                    ? BattleshipColors.accentGreen
                    : Colors.white12,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _draftBoard.isFleetComplete && !s.busy
                  ? _lockFleet
                  : null,
              child: Text(
                s.busy
                    ? 'Locking in...'
                    : (_draftBoard.isFleetComplete
                          ? 'Lock In Fleet'
                          : 'Place All ${BattleshipConfig.totalShips} Ships to Start'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShipChip(ShipType type, bool isPlaced) {
    final isSelected = _selectedShip == type;
    return GestureDetector(
      onTap: () => setState(() => _selectedShip = type),
      child: Container(
        margin: const EdgeInsets.only(right: 4),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? BattleshipColors.accentCyan.withValues(alpha: 0.25)
              : BattleshipColors.surfaceCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected
                ? BattleshipColors.accentCyan
                : (isPlaced ? BattleshipColors.accentGreen : Colors.white24),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isPlaced)
              const Padding(
                padding: EdgeInsets.only(right: 3),
                child: Icon(
                  Icons.check_circle_rounded,
                  size: 11,
                  color: BattleshipColors.accentGreen,
                ),
              ),
            Text(
              '${type.displayName} (${type.length})',
              style: TextStyle(
                color: isSelected
                    ? Colors.white
                    : (isPlaced ? Colors.white70 : BattleshipColors.textMuted),
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWaitingView(
    OnlineGameSession s,
    String opponentId,
    BoxConstraints constraints,
  ) {
    final boards = battleshipStateFromServer(s.state, s.myUserId, opponentId);
    final boardSize = math
        .min(constraints.maxWidth - 40, constraints.maxHeight * 0.45)
        .clamp(180.0, 290.0);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Column(
        children: [
          Container(
            key: const Key('battleship_waiting_opponent'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BattleshipColors.surfaceCard,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: BattleshipColors.accentGreen.withValues(alpha: 0.6),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: BattleshipColors.accentCyan,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Fleet locked! Waiting for ${s.nameOf(opponentId)} to finish placing ships...',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          BattleshipBoardWidget(
            boardSize: boardSize,
            isTargetGrid: false,
            ownBoard: boards.myBoard,
            interactive: false,
          ),
          const SizedBox(height: 14),
          OnlineReactions(session: s),
        ],
      ),
    );
  }

  Widget _buildBattleView(
    OnlineGameSession s,
    String opponentId,
    BoxConstraints constraints,
  ) {
    final boards = battleshipStateFromServer(s.state, s.myUserId, opponentId);
    final availableHeight = constraints.maxHeight - 130;
    final targetSize = (availableHeight * 0.50).clamp(200.0, 260.0).toDouble();
    final ownSize = (availableHeight * 0.28).clamp(115.0, 150.0).toDouble();

    final missileOnTarget =
        _animTargetOwnerId == opponentId ? _animTarget : null;
    final missileOnOwn =
        _animTargetOwnerId == s.myUserId ? _animTarget : null;

    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: BattleshipPlayerCard(
                  title: 'You',
                  isActive: !s.isOver && s.myTurn,
                  board: boards.myBoard,
                  accentColor: BattleshipColors.player1Color,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: BattleshipPlayerCard(
                  title: s.nameOf(opponentId),
                  isActive: !s.isOver && !s.myTurn,
                  board: boards.opponentSummaryBoard,
                  accentColor: BattleshipColors.player2Color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _buildFeedbackBanner(s, opponentId),
          if (s.error != null) ...[
            const SizedBox(height: 4),
            Text(
              s.error!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: BattleshipColors.hitColor,
                fontSize: 12,
              ),
            ),
          ],
          if (s.isOver && s.rematchLabel != null) ...[
            const SizedBox(height: 8),
            Center(
              child: AppButton(
                key: const Key('battleship_online_rematch'),
                text: s.rematchLabel!,
                width: 220,
                onPressed: s.rematch,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'TARGET RADAR',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: BattleshipColors.accentCyan,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  s.isOver
                      ? (s.winnerId == s.myUserId ? 'VICTORY' : 'DEFEAT')
                      : (s.myTurn ? 'YOUR TURN TO FIRE' : 'STANDBY'),
                  key: const Key('battleship_online_status'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    color: s.myTurn
                        ? BattleshipColors.accentGreen
                        : BattleshipColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Center(
            child: BattleshipBoardWidget(
              boardSize: targetSize,
              isTargetGrid: true,
              targetShots: boards.targetShots,
              sunkEnemyShips: boards.sunkEnemyShips,
              animatingMissileTarget: missileOnTarget,
              interactive: s.myTurn && !s.busy && !s.isOver,
              onCellTap: (coord) =>
                  s.act({'row': coord.row, 'col': coord.col}),
            ),
          ),
          const SizedBox(height: 8),
          const Row(
            children: [
              Icon(
                Icons.shield_outlined,
                size: 13,
                color: BattleshipColors.player1Color,
              ),
              SizedBox(width: 4),
              Text(
                'MY FLEET (DEFENSE)',
                style: TextStyle(
                  color: BattleshipColors.player1Color,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Center(
            child: BattleshipBoardWidget(
              boardSize: ownSize,
              isTargetGrid: false,
              ownBoard: boards.myBoard,
              animatingMissileTarget: missileOnOwn,
              interactive: false,
            ),
          ),
          const SizedBox(height: 8),
          OnlineReactions(session: s),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildFeedbackBanner(OnlineGameSession s, String opponentId) {
    if (s.isOver) {
      final won = s.winnerId == s.myUserId;
      return Container(
        key: const Key('battleship_online_feedback'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: (won ? BattleshipColors.accentGreen : BattleshipColors.hitColor)
              .withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: won ? BattleshipColors.accentGreen : BattleshipColors.hitColor,
          ),
        ),
        child: Text(
          won ? 'NAVAL VICTORY! You win!' : '${s.nameOf(s.winnerId)} wins!',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      );
    }

    final last = s.state['lastShot'] as Map?;
    if (last == null) {
      return Container(
        key: const Key('battleship_online_feedback'),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: BattleshipColors.surfaceCard,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          s.myTurn
              ? 'Select an ocean coordinate on the Target Radar to fire.'
              : 'Waiting for ${s.nameOf(opponentId)} to fire...',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: BattleshipColors.textSecondary,
            fontSize: 11.5,
          ),
        ),
      );
    }

    final row = ((last['row'] as num?)?.toInt() ?? 0) + 1;
    final colCode = String.fromCharCode(65 + ((last['col'] as num?)?.toInt() ?? 0));
    final byMe = last['shooterId'] == s.myUserId;
    final actor = byMe ? 'You' : s.nameOf(last['shooterId'] as String?);
    final isHit = last['hit'] == true;
    final isSunk = last['sunk'] == true;
    final shipName = last['sunkShipName'] as String? ?? 'Ship';

    final Color bannerColor;
    final IconData icon;
    final String message;

    if (isSunk) {
      bannerColor = BattleshipColors.shipSunk;
      icon = Icons.warning_rounded;
      message = '$actor SUNK $shipName at ($row, $colCode)!';
    } else if (isHit) {
      bannerColor = BattleshipColors.hitColor;
      icon = Icons.local_fire_department_rounded;
      message = '$actor scored a DIRECT HIT at ($row, $colCode)!';
    } else {
      bannerColor = BattleshipColors.missColor;
      icon = Icons.water_drop_rounded;
      message = '$actor missed at ($row, $colCode).';
    }

    return Container(
      key: const Key('battleship_online_feedback'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bannerColor.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: bannerColor.withValues(alpha: 0.7),
          width: 1.2,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: bannerColor, size: 16),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              message,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
