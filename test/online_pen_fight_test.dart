import 'package:classic_ludo/network/network.dart';
import 'package:classic_ludo/pen_fight/pen_fight_models.dart';
import 'package:classic_ludo/screens/online_game_router.dart';
import 'package:classic_ludo/screens/online_pen_fight_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_game_socket.dart';

Map<String, dynamic> penFightState({
  int turn = 0,
  int round = 1,
  String tableType = 'classic',
  int p1Score = 0,
  int p2Score = 0,
  String p1Type = 'balanced',
  String p2Type = 'balanced',
  double p1x = 210.0,
  double p1y = 330.0,
  double p2x = 210.0,
  double p2y = 90.0,
  String? winnerId,
  bool draw = false,
  String statusMessage = 'Drag backward from your pen and release to flick.',
  int version = 1,
  Map<String, dynamic>? lastShot,
}) =>
    {
      'players': [
        {'userId': 'me'},
        {'userId': 'you'},
      ],
      'turn': turn,
      'pens': [
        {
          'type': p1Type,
          'x': p1x,
          'y': p1y,
          'angle': -1.5707963,
          'isOffTable': false,
        },
        {
          'type': p2Type,
          'x': p2x,
          'y': p2y,
          'angle': 1.5707963,
          'isOffTable': false,
        },
      ],
      'scores': [p1Score, p2Score],
      'round': round,
      'tableType': tableType,
      'statusMessage': statusMessage,
      'lastShot': lastShot,
      'winnerId': winnerId,
      'draw': draw,
      'version': version,
      'turnDeadline': DateTime.now().millisecondsSinceEpoch + 600000,
    };

Room roomWith(Map<String, dynamic> state) => Room.fromJson({
      'id': 'r',
      'code': 'PNF234',
      'hostUserId': 'me',
      'status': 'playing',
      'maxPlayers': 2,
      'gameType': 'pen_fight',
      'gameState': state,
      'players': [
        {'userId': 'me', 'nickname': 'Me'},
        {'userId': 'you', 'nickname': 'Zed'},
      ],
    });

Future<FakeSocket> pump(
  WidgetTester t,
  Map<String, dynamic> state, {
  String me = 'me',
  double w = 390,
  double h = 844,
  double textScale = 1.0,
}) async {
  t.view.physicalSize = Size(w * 2, h * 2);
  t.view.devicePixelRatio = 2.0;
  addTearDown(() => t.view.resetPhysicalSize());
  final socket = FakeSocket();
  await t.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: OnlinePenFightScreen(
        key: UniqueKey(),
        room: roomWith(state),
        myUserId: me,
        socket: socket,
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 250));
  return socket;
}

String statusText(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('online_pen_fight_status'))).data!;

void main() {
  test('penFightControllerFromServer maps server JSON cleanly', () {
    final mapped = penFightControllerFromServer(
      penFightState(
        turn: 1,
        round: 2,
        tableType: 'hole',
        p1Score: 1,
        p2Score: 0,
        p1Type: 'heavy',
        p2Type: 'slim',
      ),
      p1Name: 'Alice',
      p2Name: 'Bob',
    );
    expect(mapped.currentTurn, PenFightPlayerId.player2);
    expect(mapped.currentRound, 2);
    expect(mapped.currentTableType, PenFightTableType.hole);
    expect(mapped.player1Score, 1);
    expect(mapped.player2Score, 0);
    expect(mapped.pen1.type, PenType.heavy);
    expect(mapped.pen2.type, PenType.slim);
    expect(mapped.player1Name, 'Alice');
    expect(mapped.player2Name, 'Bob');
  });

  test('onlineGameScreen routes pen_fight to OnlinePenFightScreen', () {
    expect(
      onlineGameScreen(roomWith(penFightState()), 'me'),
      isA<OnlinePenFightScreen>(),
    );
  });

  testWidgets('pre-break pen swap sends penType and turn gating blocks opponent',
      (t) async {
    final s = await pump(t, penFightState(turn: 0));
    expect(statusText(t), contains('Your turn'));
    await t.tap(find.byKey(const Key('online_pen_fight_pick_p1')));
    await t.pump();
    expect(s.rawMoves.single, {'penType': 'heavy'});

    // Opponent turn blocks board input.
    final s2 = await pump(t, penFightState(turn: 1));
    expect(statusText(t), contains("Zed's turn"));
    final boardRect =
        t.getRect(find.byKey(const Key('pen_fight_tabletop_area')));
    await t.timedDragFrom(
      Offset(boardRect.left + boardRect.width * 0.5,
          boardRect.top + boardRect.height * (330.0 / 420.0)),
      const Offset(0, 35),
      const Duration(milliseconds: 200),
    );
    await t.pump();
    expect(s2.rawMoves, isEmpty);
  });

  testWidgets('drag flick on your turn sends normalized shot payload',
      (t) async {
    final s = await pump(t, penFightState(turn: 0));
    final boardRect =
        t.getRect(find.byKey(const Key('pen_fight_tabletop_area')));
    final startPos = Offset(
      boardRect.left + boardRect.width * 0.5,
      boardRect.top + boardRect.height * (330.0 / 420.0),
    );
    await t.timedDragFrom(
      startPos,
      const Offset(0, 36),
      const Duration(milliseconds: 200),
    );
    await t.pump();

    expect(s.rawMoves.length, 1);
    final move = s.rawMoves.single;
    expect((move['dy'] as num).toDouble(), lessThan(-0.9));
    expect((move['power'] as num).toDouble(), greaterThanOrEqualTo(0.05));
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    // Even after local animation settles before server ack arrives, status stays
    // locked waiting for server and must NOT snap back to Your turn or replay twice.
    expect(statusText(t), contains('Shot in motion...'));

    s.stateCtl.add({
      'code': 'PNF234',
      'state': penFightState(
        turn: 1,
        p1x: 210.0,
        p1y: 160.0,
        version: 2,
        statusMessage: 'Nice shot! Next turn.',
        lastShot: {
          'shotSeq': 1,
          'shooterIndex': 0,
          'dx': 0.0,
          'dy': -1.0,
          'vx': 0.0,
          'vy': -400.0,
          'roundBefore': 1,
          'tableBefore': 'classic',
          'pensBefore': [
            {'type': 'balanced', 'x': 210.0, 'y': 330.0, 'angle': -1.57, 'isOffTable': false},
            {'type': 'balanced', 'x': 210.0, 'y': 90.0, 'angle': 1.57, 'isOffTable': false},
          ],
        },
      ),
    });
    await t.pump();
    await t.pump();
    // Immediately after server ack arrives (zero animation frames pumped):
    // must jump cleanly to Zed's turn without replaying Shot in motion a second time.
    expect(statusText(t), contains("Zed's turn"));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('pushed server shot replays and updates round and score',
      (t) async {
    final s = await pump(t, penFightState(turn: 1));
    expect(statusText(t), contains("Zed's turn"));

    final nextState = penFightState(
      turn: 0,
      round: 2,
      tableType: 'hole',
      p2Score: 1,
      version: 2,
      statusMessage: 'Knockout! Round 2 (Hole Table)',
      lastShot: {
        'shotSeq': 1,
        'shooterIndex': 1,
        'dx': 0.0,
        'dy': 1.0,
        'vx': 0.0,
        'vy': 400.0,
        'roundBefore': 1,
        'tableBefore': 'classic',
        'pensBefore': [
          {'type': 'balanced', 'x': 210.0, 'y': 330.0, 'angle': -1.57, 'isOffTable': false},
          {'type': 'balanced', 'x': 210.0, 'y': 90.0, 'angle': 1.57, 'isOffTable': false},
        ],
      },
    );

    s.stateCtl.add({'code': 'PNF234', 'state': nextState});
    await t.pump();
    for (var i = 0; i < 80; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
    expect(statusText(t), contains('Round 2'));
    expect(statusText(t), contains('Hole Table'));
    expect(statusText(t), contains('Your turn'));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('winner announcement, rematch, and reactions work', (t) async {
    final s = await pump(
      t,
      penFightState(winnerId: 'me', p1Score: 2, p2Score: 1, round: 3),
    );
    expect(statusText(t), contains('You win the match!'));
    await t.tap(find.byKey(const Key('online_pen_fight_rematch')));
    await t.pump();
    expect(s.calls, contains('rematch'));

    await t.tap(find.byKey(const Key('react_🔥')));
    await t.pump();
    expect(s.calls, contains('react:🔥'));
  });

  for (final size in [const Size(360, 640), const Size(412, 923)]) {
    testWidgets(
        'fits ${size.width.toInt()}x${size.height.toInt()} at 1.4x text',
        (t) async {
      await pump(
        t,
        penFightState(winnerId: 'you', p1Score: 1, p2Score: 2, round: 3),
        w: size.width,
        h: size.height,
        textScale: 1.4,
      );
      expect(t.takeException(), isNull);
    });
  }
}
