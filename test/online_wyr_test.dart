import 'package:classic_ludo/network/network.dart';
import 'package:classic_ludo/screens/online_game_router.dart';
import 'package:classic_ludo/screens/online_wyr_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fake_game_socket.dart';

Map<String, dynamic> wyrState({
  String phase = 'vote',
  int round = 1,
  int rounds = 5,
  List<String> voted = const [],
  List<String> readyNext = const [],
  int? myVote,
  Map<String, dynamic>? reveal,
  String? winnerId,
  bool draw = false,
  int version = 1,
}) =>
    {
      'players': [
        {'userId': 'me'},
        {'userId': 'you'},
        {'userId': 'amy'},
      ],
      'turn': 0,
      'winnerId': winnerId,
      'draw': draw,
      'version': version,
      'turnDeadline': DateTime.now().millisecondsSinceEpoch + 600000,
      'simultaneous': true,
      'round': round,
      'rounds': rounds,
      'scores': {'me': 2, 'you': 1, 'amy': 0},
      'phase': phase,
      'prompt': {
        'a': 'Explore the deep ocean',
        'b': 'Explore outer space',
      },
      'voted': voted,
      'readyNext': readyNext,
      'myVote': myVote,
      'reveal': reveal,
    };

Room roomWith(Map<String, dynamic> state) => Room.fromJson({
      'id': 'r',
      'code': 'WYR234',
      'hostUserId': 'me',
      'status': 'playing',
      'maxPlayers': 8,
      'gameType': 'wyr',
      'gameState': state,
      'players': [
        {'userId': 'me', 'nickname': 'Me'},
        {'userId': 'you', 'nickname': 'Zed'},
        {'userId': 'amy', 'nickname': 'Amy'},
      ],
    });

Future<FakeSocket> pump(
  WidgetTester t,
  Map<String, dynamic> state, {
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
      home: OnlineWyrScreen(
        key: UniqueKey(),
        room: roomWith(state),
        myUserId: 'me',
        socket: socket,
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 250));
  return socket;
}

void main() {
  test('onlineGameScreen routes wyr to OnlineWyrScreen', () {
    final screen = onlineGameScreen(roomWith(wyrState()), 'me');
    expect(screen, isA<OnlineWyrScreen>());
  });

  testWidgets('voting sends secret pick and locks double-voting', (t) async {
    final s = await pump(t, wyrState(voted: ['you']));
    expect(find.byKey(const Key('wyr_online_option_a')), findsOneWidget);
    await t.tap(find.byKey(const Key('wyr_online_option_a')));
    await t.pump();
    expect(s.rawMoves, equals([{'option': 0}]));

    final locked = await pump(
      t,
      wyrState(voted: ['me', 'you'], myVote: 0),
    );
    expect(find.textContaining('Vote locked in!'), findsOneWidget);
    await t.tap(find.byKey(const Key('wyr_online_option_b')));
    await t.pump();
    expect(locked.rawMoves, isEmpty);
  });

  testWidgets('reveal shows counts, majority, and sends ready next', (t) async {
    final s = await pump(
      t,
      wyrState(
        phase: 'reveal',
        reveal: {
          'countA': 2,
          'countB': 1,
          'majority': 0,
          'votes': {'me': 0, 'you': 0, 'amy': 1},
          'gained': {'me': 1, 'you': 1, 'amy': 0},
        },
      ),
    );
    expect(find.text('The room says...'), findsOneWidget);
    expect(t.widget<Text>(find.byKey(const Key('wyr_online_count_0'))).data, '2');
    expect(t.widget<Text>(find.byKey(const Key('wyr_online_count_1'))).data, '1');

    await t.tap(find.byKey(const Key('wyr_online_next')));
    await t.pump();
    expect(s.rawMoves, equals([{'next': true}]));
  });

  testWidgets('game over shows winner and rematch works', (t) async {
    final s = await pump(t, wyrState(winnerId: 'me'));
    expect(
      t.widget<Text>(find.byKey(const Key('wyr_online_result'))).data,
      'You win!',
    );
    await t.tap(find.byKey(const Key('wyr_online_rematch')));
    await t.pump();
    expect(s.calls, contains('rematch'));
  });

  for (final size in [const Size(360, 640), const Size(412, 923)]) {
    for (final phase in ['vote', 'reveal']) {
      testWidgets(
          '$phase fits ${size.width.toInt()}x${size.height.toInt()} at 1.4x text',
          (t) async {
        await pump(
          t,
          wyrState(
            phase: phase,
            voted: ['me'],
            myVote: 0,
            reveal: phase == 'reveal'
                ? {
                    'countA': 2,
                    'countB': 1,
                    'majority': 0,
                    'votes': {'me': 0, 'you': 0, 'amy': 1},
                    'gained': {'me': 1, 'you': 1, 'amy': 0},
                  }
                : null,
          ),
          w: size.width,
          h: size.height,
          textScale: 1.4,
        );
        expect(t.takeException(), isNull);
      });
    }
  }
}

