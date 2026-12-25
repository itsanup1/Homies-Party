import 'package:classic_ludo/cornhole/models/cornhole_models.dart';
import 'package:classic_ludo/network/network.dart';
import 'package:classic_ludo/screens/online_cornhole_screen.dart';
import 'package:classic_ludo/screens/online_game_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_game_socket.dart';

Map<String, dynamic> cornholeState({
  int turn = 0,
  int round = 1,
  int p1Score = 0,
  int p2Score = 0,
  int p1Bags = 4,
  int p2Bags = 4,
  double windSpeedX = 2.5,
  List<Map<String, dynamic>> bags = const [],
  String? winnerId,
  bool draw = false,
  String statusMessage = 'Flick toward the board to toss!',
  int version = 1,
  Map<String, dynamic>? lastShot,
  Map<String, dynamic>? lastRoundResult,
}) =>
    {
      'players': [
        {'userId': 'me'},
        {'userId': 'you'},
      ],
      'turn': turn,
      'bags': bags,
      'scores': [p1Score, p2Score],
      'bagsRemaining': [p1Bags, p2Bags],
      'round': round,
      'windSpeedX': windSpeedX,
      'lastRoundResult': lastRoundResult,
      'statusMessage': statusMessage,
      'lastShot': lastShot,
      'winnerId': winnerId,
      'draw': draw,
      'version': version,
      'turnDeadline': DateTime.now().millisecondsSinceEpoch + 600000,
    };

Room roomWith(Map<String, dynamic> state) => Room.fromJson({
      'id': 'r',
      'code': 'CRN234',
      'hostUserId': 'me',
      'status': 'playing',
      'maxPlayers': 2,
      'gameType': 'cornhole',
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
      home: OnlineCornholeScreen(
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
    t.widget<Text>(find.byKey(const Key('online_cornhole_status'))).data!;

void main() {
  test('cornholeStateFromServer maps server JSON cleanly', () {
    final mapped = cornholeStateFromServer(
      cornholeState(
        turn: 1,
        round: 3,
        p1Score: 7,
        p2Score: 4,
        p1Bags: 2,
        p2Bags: 3,
        windSpeedX: -4.2,
        bags: [
          {
            'id': 1,
            'owner': 0,
            'x': 2.0,
            'y': 60.0,
            'z': 19.0,
            'status': 'onBoard',
            'rotation': 0.0,
          },
        ],
      ),
    );
    expect(mapped.currentRound, 3);
    expect(mapped.activePlayer, CornholePlayer.blue);
    expect(mapped.redTotalScore, 7);
    expect(mapped.blueTotalScore, 4);
    expect(mapped.redBagsRemaining, 2);
    expect(mapped.blueBagsRemaining, 3);
    expect(mapped.windSpeedX, closeTo(-4.2, 1e-6));
    expect(mapped.activeBags.single.status, BagStatus.onBoard);
  });

  test('onlineGameScreen routes cornhole to OnlineCornholeScreen', () {
    expect(
      onlineGameScreen(roomWith(cornholeState()), 'me'),
      isA<OnlineCornholeScreen>(),
    );
  });

  testWidgets('blocks opponent swipe and sends normalized throw on my turn',
      (t) async {
    final opp = await pump(t, cornholeState(turn: 1));
    expect(statusText(t), contains("Zed's throw"));
    await t.fling(
      find.byKey(const Key('online_cornhole_canvas')),
      const Offset(0, -100),
      800,
    );
    await t.pump();
    expect(opp.rawMoves, isEmpty);

    final s = await pump(t, cornholeState(turn: 0));
    expect(statusText(t), contains('Your throw'));
    await t.fling(
      find.byKey(const Key('online_cornhole_canvas')),
      const Offset(8, -100),
      900,
    );
    await t.pump();
    expect(s.rawMoves.length, 1);
    final m = s.rawMoves.single;
    expect((m['aimYaw'] as num).toDouble(), inInclusiveRange(-0.35, 0.35));
    expect((m['power'] as num).toDouble(), inInclusiveRange(0.15, 1.0));
    for (var i = 0; i < 90; i++) {
      await t.pump(const Duration(milliseconds: 30));
    }
    // Even after local bag flight settles before server ack arrives, status stays
    // in flight and does NOT snap back or replay twice when ack lands.
    expect(statusText(t), 'Bag in flight...');

    s.stateCtl.add({
      'code': 'CRN234',
      'state': cornholeState(
        turn: 1,
        p1Bags: 3,
        p2Bags: 4,
        version: 2,
        statusMessage: 'On the board! (+1)',
        bags: [
          {'id': 1, 'owner': 0, 'x': 0.0, 'y': 60.0, 'z': 19.0, 'status': 'onBoard', 'rotation': 0.0},
        ],
        lastShot: {
          'shotSeq': 1,
          'shooterIndex': 0,
          'vx': 0.0,
          'vy': 300.0,
          'vz': 200.0,
          'windSpeedX': 2.5,
          'roundBefore': 1,
          'bagId': 1,
          'bagsBefore': const [],
        },
      ),
    });
    await t.pump();
    await t.pump();
    expect(statusText(t), contains("Zed's throw"));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('pushed server throw replays and advances round and wind',
      (t) async {
    final s = await pump(t, cornholeState(turn: 1, p1Bags: 0, p2Bags: 1));
    final nextState = cornholeState(
      turn: 0,
      round: 2,
      p1Score: 3,
      p2Score: 0,
      p1Bags: 4,
      p2Bags: 4,
      windSpeedX: -3.0,
      version: 2,
      statusMessage: 'Red +3 pts (3 vs 0) · Round 2',
      lastRoundResult: {'summary': 'Red +3 pts (3 vs 0)'},
      lastShot: {
        'shotSeq': 1,
        'shooterIndex': 1,
        'vx': 0.0,
        'vy': 260.0,
        'vz': 170.0,
        'windSpeedX': 2.5,
        'roundBefore': 1,
        'bagId': 8,
        'bagsBefore': [
          {
            'id': 1,
            'owner': 0,
            'x': 0.0,
            'y': 97.0,
            'z': -25.0,
            'status': 'inHole',
            'rotation': 0.0,
          },
        ],
      },
    );

    s.stateCtl.add({'code': 'CRN234', 'state': nextState});
    await t.pump();
    for (var i = 0; i < 120; i++) {
      await t.pump(const Duration(milliseconds: 30));
    }
    expect(find.textContaining('R2/8'), findsOneWidget);
    expect(find.textContaining('3.0 W'), findsOneWidget);
    expect(statusText(t), contains('Your throw'));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('winner announcement, rematch, and reactions work', (t) async {
    final s = await pump(
      t,
      cornholeState(winnerId: 'me', p1Score: 21, p2Score: 14, round: 6),
    );
    expect(statusText(t), contains('You win!'));
    await t.tap(find.byKey(const Key('online_cornhole_rematch')));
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
        cornholeState(winnerId: 'you', p1Score: 12, p2Score: 22, round: 7),
        w: size.width,
        h: size.height,
        textScale: 1.4,
      );
      expect(t.takeException(), isNull);
    });
  }
}
