import 'package:flutter/material.dart';

import '../catalog/game_catalog.dart';
import '../catalog/game_tile.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import '../ui/app_transitions.dart';
import '../network/network.dart';
import '../services/sound_service.dart';
import '../theme/universe_tokens.dart';
import '../ui/components/universe_components.dart';
import 'consent_sheet.dart';
import 'account_screen.dart';
import 'home_screen.dart';
import 'mystery_room_screen.dart';
import 'online_game_router.dart';
import 'play_widgets.dart';
import 'online_lobby_screen.dart';
import 'quick_match_screen.dart';
import 'social_screen.dart';

/// Bottom-navigation shell: Home, Games (Arcade), Party, Friends, Profile.
/// Only the active tab is built, so inactive tabs hold no state or listeners.
/// Preserves NavigationBar key 'app_nav_bar' and all 5 destinations for test compatibility.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        onBrowseGames: () => setState(() => _index = 1),
        onDiscover: () => setState(() => _index = 2),
      ),
      const GamesScreen(),
      PlayScreen(onBrowseGames: () => setState(() => _index = 1)),
      const SocialScreen(),
      const AccountScreen(title: 'Profile'),
    ];
    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        key: const Key('app_nav_bar'),
        selectedIndex: _index,
        onDestinationSelected: (i) {
          if (i != _index) {
            SoundService.instance.playSwitch();
            setState(() => _index = i);
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.casino_rounded),
            label: 'Games',
          ),
          NavigationDestination(
            icon: Icon(Icons.celebration_rounded),
            label: 'Party',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_rounded),
            label: 'Friends',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

/// Integrated Games/Arcade destination: Features dual-mode filter chips
/// (Multiplayer Arcade vs Rewind Nostalgia) while rendering the full sticker GameGrid
/// with 'games' key prefix so all existing game cards and tests are 100% retained.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key});

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  String _selectedSection = 'All';

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppPalette.backgroundGradient),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Games', style: AppTextStyles.title),
                BadgePill(
                  text: 'ARCADE UNIVERSE',
                  color: UniverseTokens.surfaceNested,
                  textColor: UniverseTokens.accentPrimary,
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Filter Pills
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final sec in ['All', 'Multiplayer', 'Rewind (Retro)'])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: GestureDetector(
                        onTap: () => setState(() => _selectedSection = sec),
                        child: BadgePill(
                          text: sec,
                          color: _selectedSection == sec
                              ? UniverseTokens.accentPrimary
                              : UniverseTokens.surface,
                          textColor: _selectedSection == sec
                              ? Colors.white
                              : UniverseTokens.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final c in GameCategory.values) ..._section(context, c),
          ],
        ),
      ),
    );
  }

  List<Widget> _section(BuildContext context, GameCategory c) {
    var games = GameCatalog.byCategory(c);
    if (_selectedSection == 'Rewind (Retro)') {
      games = games.where((g) => {'bounce', 'pen_fight', 'connect4', 'snl'}.contains(g.id)).toList();
    } else if (_selectedSection == 'Multiplayer') {
      games = games.where((g) => g.maxPlayers > 1).toList();
    }

    return [
      Text(
        c == GameCategory.board ? 'Board & Arcade Games' : 'Party Games',
        style: AppTextStyles.heading,
      ),
      const SizedBox(height: 10),
      if (games.isEmpty)
        Padding(
          key: Key('games_empty_${c.name}'),
          padding: const EdgeInsets.only(bottom: 20),
          child: Text(
            'Coming soon',
            style: AppTextStyles.body.copyWith(color: AppPalette.textSecondary),
          ),
        ),
      if (games.isNotEmpty) GameGrid(games: games, keyPrefix: 'games'),
      const SizedBox(height: 8),
    ];
  }
}

/// Lists only play options that actually work today.
class PlayScreen extends StatefulWidget {
  final VoidCallback onBrowseGames;

  /// Injectable for tests. Default: ask the server.
  final Future<AppConfig> Function()? loadConfig;
  final ApiClient? api;
  const PlayScreen({
    super.key,
    required this.onBrowseGames,
    this.loadConfig,
    this.api,
  });

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  late final ApiClient _api = widget.api ?? ApiClient();

  /// Null until the server answers. Unknown counts as available: the server
  /// refuses Quick Match itself when it is switched off.
  bool? _quickMatchOn;

  @override
  void initState() {
    super.initState();
    _loadFlags();
  }

  Future<void> _loadFlags() async {
    try {
      final c = await (widget.loadConfig ?? _api.getConfig)();
      if (mounted) setState(() => _quickMatchOn = c.publicDiscovery);
    } catch (_) {}
  }

  VoidCallback get onBrowseGames => widget.onBrowseGames;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppPalette.backgroundGradient),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Party', style: AppTextStyles.title),
            const SizedBox(height: 18),
            PartyInvite(
              onStart: () => Navigator.of(context).push(
                appPageRoute(const OnlineLobbyScreen(initialGame: 'party')),
              ),
            ),
            const SizedBox(height: 26),
            const Text('Got a code?', style: AppTextStyles.heading),
            const SizedBox(height: 10),
            RoomCodeField(
              onJoin: (code) => Navigator.of(context).push(
                appPageRoute(OnlineLobbyScreen(joinCode: code)),
              ),
            ),
            const SizedBox(height: 26),
            const Text('More ways to play', style: AppTextStyles.heading),
            const SizedBox(height: 10),
            _tile(
              key: 'play_local',
              icon: Icons.groups_rounded,
              title: 'Play on this device',
              subtitle: 'Pass the phone around, or play the computer',
              onTap: onBrowseGames,
            ),
            _tile(
              key: 'play_rooms',
              icon: Icons.meeting_room_rounded,
              title: 'Private room',
              subtitle: 'Pick one game and invite friends with a code',
              onTap: () =>
                  Navigator.of(context)
                      .push(appPageRoute(const OnlineLobbyScreen())),
            ),
            _tile(
              key: 'play_match',
              icon: Icons.person_search_rounded,
              title: 'Quick match',
              subtitle: _quickMatchOn == false
                  ? 'Not available right now. Play with friends in a private room.'
                  : 'Get paired with another player online',
              onTap: _quickMatchOn == false ? null : () => _pickGame(context),
            ),
            const SizedBox(height: 22),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                const Text('Discover', style: AppTextStyles.heading),
                BadgePill(
                  text: 'TEXT-FIRST · 18+',
                  color: UniverseTokens.surfaceNested,
                  textColor: UniverseTokens.accentPrimary,
                ),
              ],
            ),
            const SizedBox(height: 10),
            _tile(
              key: 'discover_encounters',
              icon: Icons.bolt_rounded,
              title: 'Quick Encounters',
              subtitle: 'Pair up online in a 2-player game right now',
              onTap: _quickMatchOn == false ? null : () => _pickGame(context),
            ),
            _tile(
              key: 'discover_mystery_rooms',
              icon: Icons.theater_comedy_rounded,
              title: 'Mystery Rooms',
              subtitle: 'Anonymous 18+ text rooms: 2 AM Club, Childhood.exe, Hot Takes',
              onTap: () => _openMysteryRooms(context),
            ),
            _tile(
              key: 'discover_buddies',
              icon: Icons.diversity_3_rounded,
              title: 'Gaming Buddies',
              subtitle: 'Match by intent: play, chat, chill, or surprise',
              onTap: () => _openGamingBuddies(context),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openMysteryRooms(BuildContext context) async {
    if (!await ensureConsent(context, _api) || !context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.backgroundElevated,
      builder: (ctx) => _MysteryRoomPickerSheet(api: _api),
    );
  }

  Future<void> _openGamingBuddies(BuildContext context) async {
    if (!await ensureConsent(context, _api) || !context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppPalette.backgroundElevated,
      builder: (ctx) => _GamingBuddiesSheet(api: _api),
    );
  }

  Future<void> _pickGame(BuildContext context) async {
    final game = await showModalBottomSheet<OnlineGame>(
      context: context,
      backgroundColor: AppPalette.backgroundElevated,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Pick a game', style: AppTextStyles.title),
            ),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final g in onlineGames.where((g) => !g.privateOnly))
                      ListTile(
                        key: Key('qm_pick_${g.id}'),
                        title: Text(g.title, style: AppTextStyles.heading),
                        subtitle: Text(
                          g.minPlayers == g.maxPlayers
                              ? (g.maxPlayers == 1
                                    ? '1 player'
                                    : '${g.maxPlayers} players')
                              : '${g.minPlayers}-${g.maxPlayers} players',
                          style: AppTextStyles.caption,
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.pop(ctx, g),
                      ),
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (game != null && context.mounted) {
      if (!await ensureConsent(context, _api) || !context.mounted) return;
      await Navigator.of(context)
          .push(appPageRoute(QuickMatchScreen(game: game)));
    }
  }

  Widget _tile({
    required String key,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return Card(
      key: Key(key),
      color: AppPalette.glassSurface,
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        enabled: onTap != null,
        leading: Icon(icon),
        title: Text(title, style: AppTextStyles.bodyBold),
        subtitle: Text(subtitle, style: AppTextStyles.caption),
        trailing: onTap == null ? null : const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _MysteryRoomPickerSheet extends StatefulWidget {
  final ApiClient api;
  const _MysteryRoomPickerSheet({required this.api});

  @override
  State<_MysteryRoomPickerSheet> createState() => _MysteryRoomPickerSheetState();
}

class _MysteryRoomPickerSheetState extends State<_MysteryRoomPickerSheet> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rooms = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.api.authenticateGuest();
      final rooms = await widget.api.getDiscoverRooms();
      if (!mounted) return;
      setState(() {
        _rooms = rooms;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Could not reach the game server.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Mystery & Conversation Rooms', style: AppTextStyles.title),
            const SizedBox(height: 4),
            const Text(
              'Temporary anonymous aliases · Mute, report & mutual reveal enabled',
              style: AppTextStyles.caption,
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
            else if (_error != null)
              Column(
                children: [
                  Text(_error!, style: AppTextStyles.body),
                  const SizedBox(height: 10),
                  FilledButton(onPressed: _load, child: const Text('Try again')),
                ],
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 360),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _rooms.length,
                  itemBuilder: (ctx, i) {
                    final r = _rooms[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        r['isAnonymous'] == true
                            ? Icons.theater_comedy_rounded
                            : Icons.forum_rounded,
                        color: AppPalette.confetti,
                      ),
                      title: Text('${r['title']}', style: AppTextStyles.bodyBold),
                      subtitle: Text(
                        '${r['description']} · ${r['memberCount'] ?? 0} active',
                        style: AppTextStyles.caption,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(
                          appPageRoute(
                            MysteryRoomScreen(
                              slug: '${r['slug']}',
                              title: '${r['title']}',
                              api: widget.api,
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GamingBuddiesSheet extends StatefulWidget {
  final ApiClient api;
  const _GamingBuddiesSheet({required this.api});

  @override
  State<_GamingBuddiesSheet> createState() => _GamingBuddiesSheetState();
}

class _GamingBuddiesSheetState extends State<_GamingBuddiesSheet> {
  String _intent = 'play';
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _buddies = [];

  @override
  void initState() {
    super.initState();
    _search();
  }

  Future<void> _search() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.api.authenticateGuest();
      final list = await widget.api.setDiscoverIntent(_intent);
      if (!mounted) return;
      setState(() {
        _buddies = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : 'Could not reach the game server.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Gaming Buddies', style: AppTextStyles.title),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final item in const [
                  ('play', 'Play'),
                  ('chat', 'Chat'),
                  ('chill', 'Chill'),
                  ('surprise', 'Surprise me'),
                ])
                  ChoiceChip(
                    label: Text(item.$2),
                    selected: _intent == item.$1,
                    onSelected: (_) {
                      setState(() => _intent = item.$1);
                      _search();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator()))
            else if (_error != null)
              Column(
                children: [
                  Text(_error!, style: AppTextStyles.body),
                  const SizedBox(height: 10),
                  FilledButton(onPressed: _search, child: const Text('Try again')),
                ],
              )
            else if (_buddies.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No other players are searching with an active intent right now. '
                  'Your intent is live for 15 minutes — or try Quick Match!',
                  style: AppTextStyles.caption,
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _buddies.length,
                  itemBuilder: (ctx, i) {
                    final b = _buddies[i];
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        child: Text('${b['nickname'] ?? '?'}'.substring(0, 1).toUpperCase()),
                      ),
                      title: Text('${b['nickname']}', style: AppTextStyles.bodyBold),
                      subtitle: Text('Intent: ${b['intent']}', style: AppTextStyles.caption),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
