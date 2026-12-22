import 'package:flutter/material.dart';
import '../services/sound_service.dart';
import '../ui/app_back_button.dart';
import '../ui/app_button.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'snl_board_widget.dart';
import 'snl_bot_runner.dart';
import 'snl_controller.dart';
import 'snl_dice_widget.dart';
import 'snl_game_state.dart';
import 'snl_player.dart';
import 'snl_player_card.dart';

/// Main screen for local Snakes & Ladders (Solo vs Computer & Pass & Play).
class SnlGameScreen extends StatefulWidget {
  final int initialPlayerCount;
  final bool vsComputer;
  final SnlController? controller;

  const SnlGameScreen({
    super.key,
    this.initialPlayerCount = 4,
    this.vsComputer = false,
    this.controller,
  });

  @override
  State<SnlGameScreen> createState() => _SnlGameScreenState();
}

class _SnlGameScreenState extends State<SnlGameScreen> {
  late SnlController _controller;
  late int _playerCount;
  late bool _vsComputer;
  bool _hasShownWinDialog = false;
  SnlBotRunner? _botRunner;
  SnlGameState? _prevState;

  @override
  void initState() {
    super.initState();
    SoundService.instance.preloadGame('snl');
    SoundService.instance.play('snl_start');
    _playerCount = widget.initialPlayerCount;
    _vsComputer = widget.vsComputer;
    _controller = widget.controller ??
        SnlController(
          playerCount: _playerCount,
          vsComputer: _vsComputer,
        );
    _vsComputer = _controller.vsComputer;
    _playerCount = _controller.state.players.length;
    _prevState = _controller.state;
    _controller.addListener(_onStateChanged);
    _initBotRunner();
    _botRunner?.onStateChanged();
  }

  void _initBotRunner() {
    _botRunner?.cancel();
    _botRunner = null;
    if (_controller.state.players.any((p) => p.isBot)) {
      _botRunner = SnlBotRunner(controller: _controller);
    }
  }

  bool get _isBotTurn {
    final s = _controller.state;
    return !s.isGameOver && s.currentPlayer.isBot;
  }

  void _onStateChanged() {
    if (!mounted) return;
    final state = _controller.state;
    _playTransitionSfx(_prevState, state);
    _prevState = state;
    setState(() {});

    if (state.phase == SnlTurnPhase.gameWon &&
        !_hasShownWinDialog &&
        state.winner != null) {
      _hasShownWinDialog = true;
      _botRunner?.cancel();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showWinDialog(state.winner!);
      });
    }

    _botRunner?.onStateChanged();
  }

  void _playTransitionSfx(SnlGameState? prev, SnlGameState next) {
    if (!_controller.enableDelays || prev == null) return;
    if (next.phase == SnlTurnPhase.rollingDice &&
        prev.phase != SnlTurnPhase.rollingDice) {
      SoundService.instance.playDiceShake();
      return;
    }
    if (next.phase == SnlTurnPhase.gameWon &&
        prev.phase != SnlTurnPhase.gameWon) {
      SoundService.instance.playWin();
      return;
    }
    if (next.message.contains('overshot') &&
        !prev.message.contains('overshot')) {
      SoundService.instance.playSoftOvershoot();
      return;
    }
    if (next.phase == SnlTurnPhase.animatingSnake &&
        prev.phase != SnlTurnPhase.animatingSnake) {
      SoundService.instance.playSnakeSlide();
      return;
    }
    if (next.phase == SnlTurnPhase.animatingLadder &&
        prev.phase != SnlTurnPhase.animatingLadder) {
      SoundService.instance.playLadderClimb();
      return;
    }
    // Single soft placement sound when normal move finishes (never machine-gunning every step)
    if (next.phase == SnlTurnPhase.waitingForRoll &&
        prev.phase == SnlTurnPhase.animatingMove &&
        !prev.message.contains('overshot')) {
      SoundService.instance.playTokenLand();
    }
  }

  @override
  void dispose() {
    _botRunner?.cancel();
    _controller.removeListener(_onStateChanged);
    if (widget.controller == null) _controller.dispose();
    SoundService.instance.stopAll();
    super.dispose();
  }

  void _showWinDialog(SnlPlayer winner) {
    final primaryColor = winner.primaryColor;
    final youWon = _vsComputer && !winner.isBot;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: AppPalette.panel,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppPalette.ink, width: 3),
              boxShadow: const [
                BoxShadow(color: AppPalette.ink, offset: Offset(0, 6)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: primaryColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppPalette.ink, width: 3),
                    boxShadow: const [
                      BoxShadow(color: AppPalette.ink, offset: Offset(0, 3)),
                    ],
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    color: Colors.white,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  youWon ? 'You Won!' : '${winner.name} Wins!',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.title.copyWith(
                    color: primaryColor,
                    fontSize: 26,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Reached square 100 first',
                  style: AppTextStyles.body.copyWith(
                    color: AppPalette.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _StatChip(
                        label: 'Rolls',
                        value: '${_controller.totalRolls}',
                      ),
                      _StatChip(
                        label: 'Ladders',
                        value: '${_controller.laddersClimbed}',
                      ),
                      _StatChip(
                        label: 'Snakes',
                        value: '${_controller.snakesHit}',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        text: 'Mode',
                        variant: AppButtonVariant.secondary,
                        height: 44,
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _showPlayerSelectDialog();
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppButton(
                        text: 'Play Again',
                        height: 44,
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _restartGame();
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _restartGame() {
    SoundService.instance.playClick();
    _hasShownWinDialog = false;
    _botRunner?.cancel();
    _controller.initGame(
      playerCount: _playerCount,
      vsComputer: _vsComputer,
    );
    _initBotRunner();
    _botRunner?.onStateChanged();
  }

  void _showRulesDialog() {
    SoundService.instance.playTap();
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppPalette.panel,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppPalette.ink, width: 3),
              boxShadow: const [
                BoxShadow(color: AppPalette.ink, offset: Offset(0, 5)),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.menu_book_rounded,
                      color: AppPalette.confetti,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text('How to Play', style: AppTextStyles.heading),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppPalette.textSecondary,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const _RuleLine(
                  num: '1',
                  text: 'Each player takes one roll per turn (no bonus on 6).',
                ),
                const _RuleLine(
                  num: '2',
                  text: 'Tokens enter from Start onto squares 1–6 on your first roll.',
                ),
                const _RuleLine(
                  num: '3',
                  text: 'Land at the base of a wooden ladder to climb straight up.',
                ),
                const _RuleLine(
                  num: '4',
                  text: 'Land on a snake head and you slide down to its tail.',
                ),
                const _RuleLine(
                  num: '5',
                  text: 'You need the exact roll to land on 100 and win.',
                ),
                const SizedBox(height: 14),
                AppButton(
                  text: 'Got it',
                  height: 44,
                  width: double.infinity,
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPlayerSelectDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) {
        int selectedCount = _playerCount;
        bool selectedVsCpu = _vsComputer;

        return StatefulBuilder(
          builder: (ctx, setDlgState) => AlertDialog(
            backgroundColor: AppPalette.panel,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: AppPalette.ink, width: 3),
            ),
            title: const Text(
              'Select Players',
              style: AppTextStyles.heading,
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'PASS & PLAY',
                    style: AppTextStyles.caption.copyWith(
                      color: AppPalette.confetti,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...[2, 3, 4].map((count) {
                    final isSelected =
                        !selectedVsCpu && count == selectedCount;
                    return _ModeChoiceTile(
                      label: '$count Players',
                      icon: Icons.groups_rounded,
                      selected: isSelected,
                      onTap: () => setDlgState(() {
                        selectedVsCpu = false;
                        selectedCount = count;
                      }),
                    );
                  }),
                  const SizedBox(height: 12),
                  Text(
                    'SOLO VS COMPUTER',
                    style: AppTextStyles.caption.copyWith(
                      color: AppPalette.snl,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...[2, 3, 4].map((count) {
                    final bots = count - 1;
                    final isSelected = selectedVsCpu && count == selectedCount;
                    return _ModeChoiceTile(
                      label: bots == 1 ? 'You vs 1 Bot' : 'You vs $bots Bots',
                      icon: Icons.smart_toy_rounded,
                      selected: isSelected,
                      onTap: () => setDlgState(() {
                        selectedVsCpu = true;
                        selectedCount = count;
                      }),
                    );
                  }),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(
                  'Cancel',
                  style: TextStyle(color: AppPalette.textSecondary),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppPalette.confetti,
                  foregroundColor: AppPalette.ink,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppPalette.ink, width: 2),
                  ),
                ),
                onPressed: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _playerCount = selectedCount;
                    _vsComputer = selectedVsCpu;
                    _hasShownWinDialog = false;
                  });
                  _botRunner?.cancel();
                  _controller.initGame(
                    playerCount: selectedCount,
                    vsComputer: selectedVsCpu,
                  );
                  _initBotRunner();
                  _botRunner?.onStateChanged();
                },
                child: const Text(
                  'Start',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;
    final player = state.currentPlayer;
    final primary = player.primaryColor;
    final glow = player.glowColor;
    final canRoll = state.canRollDice && !_isBotTurn;
    final isRolling = state.phase == SnlTurnPhase.rollingDice;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppPalette.backgroundGradient,
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final totalWidth = constraints.maxWidth;
              final totalHeight = constraints.maxHeight;

              final isCompactHeight = totalHeight < 720;
              final isNarrow = totalWidth < 380;
              final hPadding = isNarrow ? 10.0 : 14.0;
              final textScale = (MediaQuery.textScalerOf(context).scale(14) / 14)
                  .clamp(1.0, 1.6);
              final is4P = state.players.length > 2;
              final cardsH = (is4P
                      ? (isCompactHeight ? 86.0 : 94.0)
                      : (isCompactHeight ? 42.0 : 46.0)) *
                  textScale;
              final bannerH = (isCompactHeight ? 38.0 : 42.0) * textScale;
              final controlsH = (isCompactHeight ? 68.0 : 74.0) * textScale;
              final gap = isCompactHeight ? 6.0 : 8.0;

              return Padding(
                padding: EdgeInsets.symmetric(horizontal: hPadding),
                child: Column(
                  children: [
                    _buildTopBar(context, isCompact: isCompactHeight),
                    SizedBox(height: gap),
                    SizedBox(
                      height: cardsH,
                      child: Align(
                        alignment: Alignment.center,
                        child: _buildPlayerCards(
                          state,
                          isCompact: isCompactHeight,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: gap),
                          child: SnlBoardWidget(state: state),
                        ),
                      ),
                    ),
                    _buildStatusBanner(
                      state,
                      height: bannerH,
                      isCompact: isCompactHeight,
                    ),
                    SizedBox(height: gap),
                    _buildControls(
                      state: state,
                      player: player,
                      primary: primary,
                      glow: glow,
                      canRoll: canRoll,
                      isRolling: isRolling,
                      height: controlsH,
                      isCompact: isCompactHeight,
                    ),
                    SizedBox(height: isCompactHeight ? 6.0 : 10.0),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context, {bool isCompact = false}) {
    final modeBadge =
        _vsComputer ? 'vs ${_playerCount - 1} Bot${_playerCount > 2 ? 's' : ''}' : '${_playerCount}P';

    return Padding(
      padding: EdgeInsets.symmetric(vertical: isCompact ? 4 : 6),
      child: Row(
        children: [
          AppBackButton(
            key: const Key('snl_back_button'),
            size: isCompact ? 36 : 40,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Snakes & Ladders',
              style: AppTextStyles.heading.copyWith(
                fontSize: isCompact ? 18 : 20,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton.icon(
            key: const Key('snl_player_mode_button'),
            onPressed: _showPlayerSelectDialog,
            icon: Icon(
              _vsComputer ? Icons.smart_toy_rounded : Icons.group_rounded,
              size: 14,
            ),
            label: Text(
              modeBadge,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.cream,
              backgroundColor: AppPalette.panel,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: AppPalette.ink, width: 2),
              ),
            ),
          ),
          const SizedBox(width: 4),
          IconButton(
            key: const Key('snl_rules_button'),
            icon: const Icon(
              Icons.help_outline_rounded,
              color: AppPalette.textSecondary,
            ),
            iconSize: 20,
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(),
            tooltip: 'Rules',
            onPressed: _showRulesDialog,
          ),
          IconButton(
            key: const Key('snl_restart_button'),
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppPalette.textSecondary,
            ),
            iconSize: 20,
            padding: const EdgeInsets.all(6),
            constraints: const BoxConstraints(),
            tooltip: 'Restart',
            onPressed: _restartGame,
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerCards(SnlGameState state, {bool isCompact = false}) {
    if (state.players.length == 2) {
      return Row(
        children: [
          Expanded(
            child: SnlPlayerCard(
              player: state.players[0],
              playerIndex: 0,
              isCurrentTurn: state.currentPlayerIndex == 0,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SnlPlayerCard(
              player: state.players[1],
              playerIndex: 1,
              isCurrentTurn: state.currentPlayerIndex == 1,
            ),
          ),
        ],
      );
    }

    if (state.players.length == 3) {
      return Row(
        children: List.generate(3, (i) {
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < 2 ? 6.0 : 0.0),
              child: SnlPlayerCard(
                player: state.players[i],
                playerIndex: i,
                isCurrentTurn: state.currentPlayerIndex == i,
              ),
            ),
          );
        }),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: SnlPlayerCard(
                player: state.players[0],
                playerIndex: 0,
                isCurrentTurn: state.currentPlayerIndex == 0,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SnlPlayerCard(
                player: state.players[1],
                playerIndex: 1,
                isCurrentTurn: state.currentPlayerIndex == 1,
              ),
            ),
          ],
        ),
        SizedBox(height: isCompact ? 4 : 6),
        Row(
          children: [
            Expanded(
              child: SnlPlayerCard(
                player: state.players[2],
                playerIndex: 2,
                isCurrentTurn: state.currentPlayerIndex == 2,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SnlPlayerCard(
                player: state.players[3],
                playerIndex: 3,
                isCurrentTurn: state.currentPlayerIndex == 3,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatusBanner(
    SnlGameState state, {
    required double height,
    bool isCompact = false,
  }) {
    final Color badgeColor;
    final IconData icon;
    switch (state.phase) {
      case SnlTurnPhase.animatingSnake:
        badgeColor = AppPalette.candy;
        icon = Icons.south_east_rounded;
        break;
      case SnlTurnPhase.animatingLadder:
        badgeColor = AppPalette.mint;
        icon = Icons.north_east_rounded;
        break;
      case SnlTurnPhase.gameWon:
        badgeColor = AppPalette.confetti;
        icon = Icons.emoji_events_rounded;
        break;
      default:
        badgeColor = state.currentPlayer.primaryColor;
        icon = Icons.casino_rounded;
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppPalette.panel,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppPalette.ink, width: 2),
          boxShadow: const [
            BoxShadow(color: AppPalette.ink, offset: Offset(0, 2.5)),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: badgeColor,
                shape: BoxShape.circle,
                border: Border.all(color: AppPalette.ink, width: 1.5),
              ),
              child: Icon(icon, size: 13, color: AppPalette.ink),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                state.message,
                style: TextStyle(
                  color: AppPalette.cream,
                  fontSize: isCompact ? 12 : 13,
                  fontWeight: FontWeight.w700,
                ),
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControls({
    required SnlGameState state,
    required SnlPlayer player,
    required Color primary,
    required Color glow,
    required bool canRoll,
    required bool isRolling,
    required double height,
    bool isCompact = false,
  }) {
    final subtitle = player.isBot && !state.isGameOver
        ? 'CPU playing...'
        : canRoll
            ? 'Tap dice or Roll'
            : isRolling
                ? 'Rolling...'
                : state.isAnimating
                    ? 'Moving...'
                    : 'Game over';

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 14,
          vertical: isCompact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: AppPalette.panel,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppPalette.ink, width: 2.5),
          boxShadow: const [
            BoxShadow(color: AppPalette.ink, offset: Offset(0, 4)),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Container(
                    width: isCompact ? 32 : 36,
                    height: isCompact ? 32 : 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        center: const Alignment(-0.3, -0.3),
                        radius: 0.9,
                        colors: [primary, player.darkColor],
                      ),
                      border: Border.all(color: AppPalette.ink, width: 2),
                    ),
                    child: Center(
                      child: player.isBot
                          ? const Icon(
                              Icons.smart_toy_rounded,
                              color: Colors.white,
                              size: 16,
                            )
                          : Text(
                              player.name[0].toUpperCase(),
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: isCompact ? 14 : 16,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          player.name,
                          style: AppTextStyles.heading.copyWith(
                            fontSize: isCompact ? 15 : 17,
                            color: Colors.white,
                          ),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          subtitle,
                          style: TextStyle(
                            color: canRoll
                                ? AppPalette.confetti
                                : AppPalette.textSecondary,
                            fontSize: isCompact ? 11 : 12,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SnlDiceWidget(
                  key: const Key('snl_dice_widget'),
                  value: state.diceValue,
                  isRolling: isRolling,
                  canRoll: canRoll,
                  playerColor: player.color,
                  accentColor: primary,
                  size: isCompact ? 42 : 46,
                  onRoll: canRoll ? () => _controller.rollDice() : null,
                ),
                const SizedBox(width: 10),
                SizedBox(
                  width: isCompact ? 78 : 88,
                  height: isCompact ? 42 : 46,
                  child: ElevatedButton(
                    key: const Key('snl_roll_button'),
                    onPressed: canRoll ? () => _controller.rollDice() : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppPalette.confetti,
                      foregroundColor: AppPalette.ink,
                      disabledBackgroundColor: Colors.white12,
                      disabledForegroundColor: Colors.white38,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: canRoll ? AppPalette.ink : Colors.white24,
                          width: 2.5,
                        ),
                      ),
                      elevation: canRoll ? 2 : 0,
                    ),
                    child: Text(
                      'ROLL',
                      maxLines: 1,
                      softWrap: false,
                      style: AppTextStyles.button.copyWith(
                        color: canRoll ? AppPalette.ink : Colors.white38,
                        fontSize: isCompact ? 14 : 15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChoiceTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeChoiceTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? AppPalette.confetti.withValues(alpha: 0.2)
                : Colors.black.withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected
                  ? AppPalette.confetti
                  : Colors.white.withValues(alpha: 0.16),
              width: selected ? 2 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: selected ? AppPalette.confetti : AppPalette.textSecondary,
                size: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: selected
                        ? AppPalette.cream
                        : AppPalette.textSecondary,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
              ),
              if (selected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppPalette.confetti,
                  size: 18,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RuleLine extends StatelessWidget {
  final String num;
  final String text;
  const _RuleLine({required this.num, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppPalette.confetti,
              shape: BoxShape.circle,
              border: Border.all(color: AppPalette.ink, width: 1.5),
            ),
            child: Text(
              num,
              style: const TextStyle(
                color: AppPalette.ink,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.body.copyWith(color: AppPalette.cream),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  const _StatChip({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: AppTextStyles.heading.copyWith(
            color: AppPalette.confetti,
            fontSize: 20,
          ),
        ),
        Text(label, style: AppTextStyles.caption),
      ],
    );
  }
}
