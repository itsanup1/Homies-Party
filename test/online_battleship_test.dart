import 'package:classic_ludo/battleship/battleship_models.dart';
import 'package:classic_ludo/network/network.dart';
import 'package:classic_ludo/screens/online_battleship_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_game_socket.dart';

Map<String, dynamic> bsState({
  String phase = 'battle',
  bool simultaneous = false,
  int turn = 0,
  int version = 1,
  Map<String, bool>? placed,
  List<Map<String, dynamic>>? myFleet,
  Map<String, List<Map<String, dynamic>>>? shots,
  Map<String, List<Map<String, dynamic>>>? sunkShips,
  Map<String, dynamic>? lastShot,
  String? winnerId,
}) =>
    {
      'players': [
        {'userId': 'me'},
        {'userId': 'you'},
      ],
      'turn': turn,
      'winnerId': winnerId,
      'draw': false,
      'version': version,
      'turnDeadline': DateTime.now().millisecondsSinceEpoch + 600000,
      'simultaneous': simultaneous,
      'phase': phase,
      'placed': placed ?? {'me': true, 'you': true},
      'myFleet': myFleet ??
          [
            {'type': 'battleship', 'row': 0, 'col': 0, 'orientation': 'horizontal'},
            {'type': 'cruiser', 'row': 2, 'col': 0, 'orientation': 'horizontal'},
            {'type': 'submarine', 'row': 4, 'col': 0, 'orientation': 'horizontal'},
            {'type': 'destroyer', 'row': 6, 'col': 0, 'orientation': 'horizontal'},
          ],
      'shots': shots ?? {'me': [], 'you': []},
      'sunkShips': sunkShips ?? {'me': [], 'you': []},
      'lastShot': lastShot,
    };

Room bsRoom(Map<String, dynamic> state) => Room.fromJson({
      'id': 'r',
      'code': 'BAT234',
      'hostUserId': 'me',
      'status': 'playing',
      'maxPlayers': 2,
      'gameType': 'battleship',
      'gameState': state,
      'players': [
        {'userId': 'me', 'nickname': 'Me'},
        {'userId': 'you', 'nickname': 'Zed'},
      ],
    });

class RecordingBsSocket extends FakeSocket {
  final sentMoves = <Map<String, dynamic>>[];

  @override
  Future<void> move(
    String code,
    Map<String, dynamic> input, {
    int? expectedRevision,
  }) async {
    sentMoves.add(input);
    return super.move(code, input, expectedRevision: expectedRevision);
  }
}

Future<RecordingBsSocket> pumpBs(
  WidgetTester t,
  Map<String, dynamic> state, {
  String me = 'me',
  double w = 390,
  double h = 844,
  double scale = 1.0,
}) async {
  t.view.physicalSize = Size(w * 2, h * 2);
  t.view.devicePixelRatio = 2.0;
  addTearDown(() => t.view.resetPhysicalSize());
  final socket = RecordingBsSocket();
  await t.pumpWidget(
    MaterialApp(
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: OnlineBattleshipScreen(
        key: UniqueKey(),
        room: bsRoom(state),
        myUserId: me,
        socket: socket,
        enableMissileAnimation: false,
      ),
    ),
  );
  await t.pump();
  await t.pump(const Duration(milliseconds: 50));
  return socket;
}

void main() {
  test('maps projected state to own board and target radar without enemy ships', () {
    final mapped = battleshipStateFromServer(
      bsState(
        shots: {
          'me': [
            {'row': 0, 'col': 0, 'hit': true},
            {'row': 1, 'col': 1, 'hit': false},
          ],
          'you': [
            {'row': 7, 'col': 0, 'hit': true},
            {'row': 7, 'col': 1, 'hit': true},
            {'row': 3, 'col': 3, 'hit': false},
          ],
        },
        sunkShips: {
          'me': [],
          'you': [
            {'type': 'destroyer', 'row': 7, 'col': 0, 'orientation': 'horizontal'},
          ],
        },
      ),
      'me',
      'you',
    );
    expect(mapped.myBoard.placedShipCount, 4);
    expect(mapped.myBoard.shotStatusAt(const Coordinate(0, 0)), CellShotStatus.hit);
    expect(mapped.myBoard.shotStatusAt(const Coordinate(1, 1)), CellShotStatus.miss);
    expect(mapped.targetShots[const Coordinate(7, 0)], CellShotStatus.hit);
    expect(mapped.targetShots[const Coordinate(3, 3)], CellShotStatus.miss);
    expect(mapped.sunkEnemyShips.length, 1);
    expect(mapped.opponentSummaryBoard.isShipSunk(ShipType.destroyer), isTrue);
    expect(mapped.opponentSummaryBoard.isShipSunk(ShipType.battleship), isFalse);
  });

  testWidgets('placement phase allows random fleet and locking in simultaneously',
      (t) async {
    final s = await pumpBs(
      t,
      bsState(
        phase: 'placement',
        simultaneous: true,
        placed: {'me': false, 'you': false},
        myFleet: const [],
      ),
    );
    expect(find.byKey(const Key('battleship_online_phase')), findsOneWidget);
    await t.tap(find.byKey(const Key('battleship_online_random')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('battleship_lock_fleet')));
    await t.pumpAndSettle();

    expect(s.sentMoves.length, 1);
    expect((s.sentMoves.single['fleet'] as List).length, 4);
  });

  testWidgets('shows waiting screen after fleet lock until opponent places',
      (t) async {
    await pumpBs(
      t,
      bsState(
        phase: 'placement',
        simultaneous: true,
        placed: {'me': true, 'you': false},
      ),
    );
    expect(find.byKey(const Key('battleship_waiting_opponent')), findsOneWidget);
  });

  testWidgets('battle phase fires shot only on my turn and renders victory rematch',
      (t) async {
    final mySocket = await pumpBs(t, bsState(phase: 'battle', turn: 0));
    await t.tap(find.byKey(const Key('target_cell_3_4')));
    await t.pump();
    expect(mySocket.sentMoves.single, {'row': 3, 'col': 4});

    final waitSocket = await pumpBs(t, bsState(phase: 'battle', turn: 1));
    await t.tap(find.byKey(const Key('target_cell_3_4')));
    await t.pump();
    expect(waitSocket.sentMoves, isEmpty);

    final winSocket = await pumpBs(
      t,
      bsState(phase: 'battle', winnerId: 'me'),
    );
    expect(find.textContaining('NAVAL VICTORY'), findsOneWidget);
    await t.tap(find.byKey(const Key('battleship_online_rematch')));
    await t.pump();
    expect(winSocket.calls, contains('rematch'));
  });

  for (final size in [const Size(360, 640), const Size(412, 923)]) {
    testWidgets(
        'online battleship fits ${size.width.toInt()}x${size.height.toInt()} at 1.4x text',
        (t) async {
      await pumpBs(
        t,
        bsState(phase: 'battle', turn: 0),
        w: size.width,
        h: size.height,
        scale: 1.4,
      );
      expect(t.takeException(), isNull);
      await pumpBs(
        t,
        bsState(
          phase: 'placement',
          simultaneous: true,
          placed: {'me': false, 'you': false},
          myFleet: const [],
        ),
        w: size.width,
        h: size.height,
        scale: 1.4,
      );
      expect(t.takeException(), isNull);
    });
  }
}
