import 'package:classic_ludo/network/network.dart';
import 'package:classic_ludo/screens/direct_message_screen.dart';
import 'package:classic_ludo/screens/mystery_room_screen.dart';
import 'package:classic_ludo/screens/social_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUniverseApi extends ApiClient {
  final List<Map<String, dynamic>> sentDms = [];
  final List<String> roomMsgs = [];

  @override
  Future<UserProfile> authenticateGuest() async =>
      UserProfile(id: 'me', nickname: 'Alice', createdAt: DateTime(2026));

  @override
  Future<List<SocialPlayer>> getFriends() async => const [
    SocialPlayer(userId: 'bob', nickname: 'Bob', relation: 'friend', online: true),
  ];

  @override
  Future<FriendRequests> getFriendRequests() async => const FriendRequests();

  @override
  Future<List<SocialPlayer>> getRecentPlayers() async => const [];

  @override
  Future<List<SocialPlayer>> getBlocked() async => const [];

  @override
  Future<List<Map<String, dynamic>>> getMessages(String friendId) async => [
    {
      'id': 'm1',
      'senderId': 'me',
      'recipientId': friendId,
      'body': 'Hey Bob!',
      'readAt': '2026-11-26T00:00:00Z',
    },
  ];

  @override
  Future<Map<String, dynamic>> sendMessage(String friendId, String body) async {
    final msg = {
      'id': 'm2',
      'senderId': 'me',
      'recipientId': friendId,
      'body': body,
      'readAt': null,
    };
    sentDms.add(msg);
    return msg;
  }

  @override
  Future<Map<String, dynamic>> joinDiscoverRoom(String slug) async => {
    'room': {'slug': slug, 'title': '2 AM Club', 'isAnonymous': true},
    'alias': 'NeonFox#42',
    'members': [
      {'alias': 'NeonFox#42', 'isMe': true},
      {'alias': 'MidnightOwl#17', 'isMe': false},
    ],
    'messages': [
      {'id': 'rm1', 'alias': 'MidnightOwl#17', 'body': 'Late night vibes', 'isMe': false},
    ],
  };

  @override
  Future<Map<String, dynamic>> sendDiscoverMessage(String slug, String body) async {
    roomMsgs.add(body);
    return {'id': 'rm2', 'alias': 'NeonFox#42', 'body': body, 'isMe': true};
  }
}

void main() {
  testWidgets('SocialScreen shows real online presence for friends', (t) async {
    final api = _FakeUniverseApi();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: SocialScreen(api: api))));
    await t.pumpAndSettle();

    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);
  });

  testWidgets('DirectMessageScreen shows history, read status, and sends DM', (t) async {
    final api = _FakeUniverseApi();
    const friend = SocialPlayer(userId: 'bob', nickname: 'Bob', relation: 'friend', online: true);
    await t.pumpWidget(MaterialApp(home: DirectMessageScreen(friend: friend, api: api)));
    await t.pumpAndSettle();

    expect(find.text('Online now'), findsOneWidget);
    expect(find.text('Hey Bob!'), findsOneWidget);
    expect(find.text('✓✓ Read'), findsOneWidget);

    await t.enterText(find.byKey(const Key('dm_input')), 'Play Ludo?');
    await t.tap(find.byKey(const Key('dm_send')));
    await t.pumpAndSettle();

    expect(api.sentDms.length, 1);
    expect(find.text('Play Ludo?'), findsOneWidget);
  });

  testWidgets('MysteryRoomScreen displays temporary alias and messages', (t) async {
    final api = _FakeUniverseApi();
    await t.pumpWidget(
      MaterialApp(
        home: MysteryRoomScreen(slug: '2am-club', title: '2 AM Club', api: api),
      ),
    );
    await t.pumpAndSettle();

    expect(find.text('2 AM Club'), findsOneWidget);
    expect(find.textContaining('Alias: NeonFox#42'), findsOneWidget);
    expect(find.text('Late night vibes'), findsOneWidget);

    await t.enterText(find.byKey(const Key('mystery_msg_input')), 'Hello night crew');
    await t.tap(find.byKey(const Key('mystery_msg_send')));
    await t.pumpAndSettle();

    expect(api.roomMsgs, ['Hello night crew']);
    expect(find.text('Hello night crew'), findsOneWidget);
  });
}
