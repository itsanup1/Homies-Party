import 'package:classic_ludo/network/network.dart';
import 'package:classic_ludo/screens/account_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _PreviewApi extends ApiClient {
  @override
  Future<UserProfile> authenticateGuest() async => _me;

  @override
  Future<UserProfile> getProfile() async => _me;

  @override
  Future<Progress> getProgress() async => const Progress(
        xp: 80,
        level: 3,
        levelStartXp: 50,
        nextLevelXp: 120,
        played: 14,
        wins: 6,
      );
}

final _me = UserProfile(
  id: 'me',
  nickname: 'Guest1234',
  createdAt: DateTime(2026),
);

void main() {
  testWidgets('profile preview', (t) async {
    t.view.physicalSize = const Size(390 * 2, 844 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.resetPhysicalSize);
    await t.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF140A2E),
        ),
        home: AccountScreen(api: _PreviewApi()),
      ),
    );
    await t.pumpAndSettle();
    await expectLater(
      find.byType(AccountScreen),
      matchesGoldenFile('goldens/profile_before.png'),
    );
  });
}
