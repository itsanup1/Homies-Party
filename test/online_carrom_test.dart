import 'package:classic_ludo/carrom/carrom_models.dart';
import 'package:classic_ludo/network/network.dart';
import 'package:classic_ludo/screens/online_carrom_screen.dart';
import 'package:classic_ludo/screens/online_game_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_game_socket.dart';

Map<String, dynamic> carromState({
  int turn = 0,
  double strikerX = 400.0,
  double? strikerY,
  String queenStatus = 'onBoard',
  int? queenPocketedBy,
  int p1Score = 0,
  int p2Score = 0,
  String? winnerId,
  bool draw = false,
  String statusMessage = "White's turn",
  int version = 1,
}) =>
    {
      'players': [
        {'userId': 'me'},
        {'userId': 'you'},
      ],
      'turn': turn,
      'coins': [
        {'id': 1, 'type': 'queen', 'x': 400.0, 'y': 400.0, 'isPocketed': false},
        {'id': 2, 'type': 'white', 'x': 430.0, 'y': 400.0, 'isPocketed': false},
        {'id': 3, 'type': 'black', 'x': 370.0, 'y': 400.0, 'isPocketed': false},
      ],
      'strikerX': strikerX,
      'strikerY': strikerY ?? (turn == 0 ? 640.0 : 160.0),
      'queenStatus': queenStatus,
      'queenPocketedBy': queenPocketedBy,
      'scores': [
        {
          'whitePocketed': p1Score ~/ 20,
          'blackPocketed': 0,
          'hasCoveredQueen': false,
          'score': p1Score,
        },
        {
          'whitePocketed': 0,
          'blackPocketed': p2Score ~/ 10,
          'hasCoveredQueen': false,
          'score': p2Score,
        },
      ],
      'statusMessage': statusMessage,
      'lastShot': null,
      'winnerId': winnerId,
      'draw': draw,
      'version': version,
      'turnDeadline': DateTime.now().millisecondsSinceEpoch + 600000,
    };

Room roomWith(Map<String, dynamic> state) => Room.fromJson({
      'id': 'r',
      'code': 'CRM234',
      'hostUserId': 'me',
      'status': 'playing',
      'maxPlayers': 2,
      'gameType': 'carrom',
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
      home: OnlineCarromScreen(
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
    t.widget<Text>(find.byKey(const Key('online_carrom_status'))).data!;

void main() {
  test('carromStateFromServer maps server JSON cleanly', () {
    final mapped = carromStateFromServer(
      carromState(
        turn: 1,
        queenStatus: 'pendingCover',
        queenPocketedBy: 1,
        p1Score: 40,
        p2Score: 30,
      ),
      p1Name: 'Alice',
      p2Name: 'Bob',
    );
    expect(mapped.currentTurn, CarromPlayerId.player2);
    expect(mapped.queenStatus, QueenStatus.pendingCover);
    expect(mapped.queenPocketedBy, CarromPlayerId.player2);
    expect(mapped.player1.name, 'Alice');
    expect(mapped.player1.score, 40);
    expect(mapped.player2.score, 30);
    expect(mapped.coins.length, 3);
  });

  test('onlineGameScreen routes carrom to OnlineCarromScreen', () {
    expect(
      onlineGameScreen(roomWith(carromState()), 'me'),
      isA<OnlineCarromScreen>(),
    );
  });

  testWidgets('renders active turn slider and blocks opponent slider',
      (t) async {
    await pump(t, carromState(turn: 0));
    expect(statusText(t), contains('Your turn'));
    expect(find.byKey(const Key('online_carrom_slider')), findsOneWidget);
    expect(find.text('You are White (bottom baseline)'), findsOneWidget);

    await pump(t, carromState(turn: 1));
    expect(statusText(t), contains("Zed's turn"));
    expect(find.byKey(const Key('online_carrom_slider')), findsNothing);
  });

  testWidgets('drag shot on your turn sends normalized shot payload', (t) async {
    final s = await pump(t, carromState(turn: 0, strikerX: 400));
    final boardRect = t.getRect(find.byKey(const Key('online_carrom_board')));
    // Start slightly below center of striker (400, 640) so drag enters aiming immediately.
    final startPos = Offset(
      boardRect.left + boardRect.width * 0.5,
      boardRect.top + boardRect.height * 0.815,
    );
    await t.timedDragFrom(
      startPos,
      const Offset(0, 70),
      const Duration(milliseconds: 200),
    );
    await t.pump();

    expect(s.rawMoves.length, 1);
    final move = s.rawMoves.single;
    expect(move['strikerX'], closeTo(400.0, 2.0));
    expect((move['dy'] as num).toDouble(), lessThan(-0.9));
    expect((move['power'] as num).toDouble(), greaterThan(0.05));
    await t.pump(const Duration(seconds: 7));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('pushed server shot replays and updates score and turn',
      (t) async {
    final s = await pump(t, carromState(turn: 1));
    expect(statusText(t), contains("Zed's turn"));

    final nextState = carromState(
      turn: 0,
      version: 2,
      p2Score: 10,
      statusMessage: 'Nice shot!',
    )..['lastShot'] = {
        'shotSeq': 2,
        'shooterIndex': 1,
        'strikerX': 400.0,
        'strikerY': 160.0,
        'vx': 0.0,
        'vy': 400.0,
        'coinsBefore': [
          {'id': 1, 'type': 'queen', 'x': 400.0, 'y': 400.0, 'isPocketed': false},
        ],
      };

    s.stateCtl.add({'code': 'CRM234', 'state': nextState});
    await t.pump();
    await t.pump(const Duration(seconds: 7));
    expect(statusText(t), contains('Your turn'));
    expect(find.textContaining('10 pts'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('winner announcement, rematch, and reactions work', (t) async {
    final s = await pump(t, carromState(winnerId: 'me', p1Score: 100));
    expect(statusText(t), 'You win!');
    await t.tap(find.byKey(const Key('online_carrom_rematch')));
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
        carromState(winnerId: 'you', p1Score: 40, p2Score: 120),
        w: size.width,
        h: size.height,
        textScale: 1.4,
      );
      expect(t.takeException(), isNull);
    });
  }
}
