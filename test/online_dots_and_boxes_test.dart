import 'package:classic_ludo/network/network.dart';
import 'package:classic_ludo/screens/online_dots_and_boxes_screen.dart';
import 'package:classic_ludo/screens/online_game_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_game_socket.dart';

Map<String, dynamic> dabState({
  int turn = 0,
  List<int> scores = const [0, 0],
  String? winner,
  bool draw = false,
  int version = 1,
}) => {
  'players': [
    {'userId': 'me'},
    {'userId': 'you'},
  ],
  'turn': turn,
  'rows': 4,
  'cols': 4,
  'hEdges': List.generate(5, (_) => List.filled(4, 0)),
  'vEdges': List.generate(4, (_) => List.filled(5, 0)),
  'boxes': List.generate(4, (_) => List.filled(4, 0)),
  'scores': scores,
  'lastEdge': null,
  'completedBoxes': const [],
  'winnerId': winner,
  'draw': draw,
  'version': version,
  'turnDeadline': DateTime.now().millisecondsSinceEpoch + 600000,
};

Room roomWith(Map<String, dynamic> state) => Room.fromJson({
  'id': 'r',
  'code': 'DAB234',
  'hostUserId': 'me',
  'status': 'playing',
  'maxPlayers': 2,
  'gameType': 'dots_and_boxes',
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
      home: OnlineDotsAndBoxesScreen(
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

String status(WidgetTester t) =>
    t.widget<Text>(find.byKey(const Key('dab_online_status'))).data!;

void main() {
  test(
    'onlineGameScreen routes dots_and_boxes to OnlineDotsAndBoxesScreen',
    () {
      final screen = onlineGameScreen(roomWith(dabState()), 'me');
      expect(screen, isA<OnlineDotsAndBoxesScreen>());
    },
  );

  testWidgets(
    'renders turn status, identity, and handles edge taps only on turn',
    (t) async {
      final mine = await pump(t, dabState(turn: 0));
      expect(status(t), 'Your turn');
      expect(find.text('You are pink'), findsOneWidget);

      // Tapping near top-left horizontal edge (row 0, col 0) sends a move.
      final boardRect = t.getRect(find.byKey(const Key('dab_online_board')));
      const pad = 22.0;
      final usable =
          (boardRect.width < boardRect.height
              ? boardRect.width
              : boardRect.height) -
          pad * 2;
      final step = usable / 4;
      final originX = boardRect.left + (boardRect.width - 4 * step) / 2;
      final originY = boardRect.top + (boardRect.height - 4 * step) / 2;
      await t.tapAt(Offset(originX + 0.5 * step, originY));
      await t.pump();
      expect(
        mine.rawMoves,
        equals([
          {'horizontal': true, 'row': 0, 'col': 0},
        ]),
      );

      // On opponent turn, edge taps are ignored.
      final theirs = await pump(t, dabState(turn: 1));
      expect(status(t), "Zed's turn");
      await t.tapAt(Offset(originX + 0.5 * step, originY));
      await t.pump();
      expect(theirs.rawMoves, isEmpty);
    },
  );

  testWidgets('win, tie, rematch, and reactions work', (t) async {
    await pump(t, dabState(winner: 'me', scores: [9, 7]));
    expect(status(t), 'You win!');

    final tied = await pump(t, dabState(draw: true, scores: [8, 8]));
    expect(status(t), "It's a tie!");

    await t.tap(find.byKey(const Key('dab_online_rematch')));
    await t.pump();
    expect(tied.calls, contains('rematch'));

    await t.tap(find.byKey(const Key('react_🔥')));
    await t.pump();
    expect(tied.calls, contains('react:🔥'));
  });

  for (final size in [const Size(360, 640), const Size(412, 923)]) {
    testWidgets(
      'fits ${size.width.toInt()}x${size.height.toInt()} at 1.4x text',
      (t) async {
        await pump(
          t,
          dabState(winner: 'you', scores: [6, 10]),
          w: size.width,
          h: size.height,
          textScale: 1.4,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
}
