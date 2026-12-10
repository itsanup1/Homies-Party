import 'package:flutter/material.dart';

import '../network/network.dart';
import '../ui/app_button.dart';
import '../ui/app_card.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import 'online_reactions.dart';
import 'round_game_widgets.dart';

const _wyrOptionColors = [
  [Color(0xFFFF5C8A), Color(0xFFFF8FB0)], // Option A
  [Color(0xFF3DB8FF), Color(0xFF8BD5FF)], // Option B
];

/// Online Would You Rather for 2-8 players. Each round every player votes in
/// secret at the same time; the server reveals who picked what once everyone
/// votes or the round clock runs out. Majority scores +1; ties score nothing.
class OnlineWyrScreen extends StatefulWidget {
  final Room room;
  final String myUserId;

  /// Injectable for tests; defaults to the live Socket.IO connection.
  final GameSocket? socket;

  const OnlineWyrScreen({
    super.key,
    required this.room,
    required this.myUserId,
    this.socket,
  });

  @override
  State<OnlineWyrScreen> createState() => _OnlineWyrScreenState();
}

class _OnlineWyrScreenState extends State<OnlineWyrScreen> {
  late final OnlineGameSession _session = OnlineGameSession(
    room: widget.room,
    myUserId: widget.myUserId,
    socket: widget.socket ?? SocketService(),
  );

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppPalette.backgroundGradient,
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: ListenableBuilder(
              listenable: _session,
              builder: (context, _) {
                final s = _session;
                return Column(
                  children: [
                    RoundGameHeader(session: s),
                    const SizedBox(height: 12),
                    Expanded(
                      child: SingleChildScrollView(child: _body(s)),
                    ),
                    OnlineReactions(session: s),
                    if (s.error != null)
                      Text(
                        s.error!,
                        key: const Key('wyr_online_error'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption.copyWith(
                          color: AppPalette.danger,
                        ),
                      ),
                    if (s.isOver && s.rematchLabel != null)
                      AppButton(
                        key: const Key('wyr_online_rematch'),
                        text: s.rematchLabel!,
                        width: double.infinity,
                        onPressed: s.rematch,
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(OnlineGameSession s) {
    if (s.isOver) {
      return _finalScores(s);
    }

    final phase = '${s.state['phase']}';
    final prompt = (s.state['prompt'] as Map?) ?? const {};
    final optA = '${prompt['a'] ?? ''}';
    final optB = '${prompt['b'] ?? ''}';

    if (phase == 'vote') {
      final voted = ((s.state['voted'] as List?) ?? const []).cast<String>();
      final iVoted = voted.contains(s.myUserId);
      final myVote = (s.state['myVote'] as num?)?.toInt();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Would you rather...',
            style: AppTextStyles.title.copyWith(fontSize: 24),
          ),
          const SizedBox(height: 14),
          _voteCard(
            key: const Key('wyr_online_option_a'),
            index: 0,
            text: optA,
            picked: iVoted && myVote == 0,
            disabled: iVoted || s.busy,
            onTap: () => s.act({'option': 0}),
          ),
          const SizedBox(height: 10),
          const Center(child: Text('or', style: AppTextStyles.heading)),
          const SizedBox(height: 10),
          _voteCard(
            key: const Key('wyr_online_option_b'),
            index: 1,
            text: optB,
            picked: iVoted && myVote == 1,
            disabled: iVoted || s.busy,
            onTap: () => s.act({'option': 1}),
          ),
          const SizedBox(height: 14),
          Text(
            iVoted
                ? 'Vote locked in! (${voted.length} of ${s.players.length} voted)'
                : 'Pick secretly · ${voted.length} of ${s.players.length} voted',
            key: const Key('wyr_online_progress'),
            textAlign: TextAlign.center,
            style: AppTextStyles.caption,
          ),
        ],
      );
    }

    // phase == 'reveal'
    final reveal = (s.state['reveal'] as Map?) ?? const {};
    final countA = (reveal['countA'] as num?)?.toInt() ?? 0;
    final countB = (reveal['countB'] as num?)?.toInt() ?? 0;
    final majority = (reveal['majority'] as num?)?.toInt() ?? -1;
    final votes = (reveal['votes'] as Map?) ?? const {};
    final readyNext =
        ((s.state['readyNext'] as List?) ?? const []).cast<String>();
    final iReady = readyNext.contains(s.myUserId);
    final round = (s.state['round'] as num?)?.toInt() ?? 1;
    final rounds = (s.state['rounds'] as num?)?.toInt() ?? 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          majority == -1 ? 'A tie! Nobody scores.' : 'The room says...',
          key: const Key('wyr_online_reveal_title'),
          style: AppTextStyles.title.copyWith(fontSize: 24),
        ),
        const SizedBox(height: 14),
        _revealRow(s, 0, optA, countA, majority == 0, votes),
        const SizedBox(height: 12),
        _revealRow(s, 1, optB, countB, majority == 1, votes),
        const SizedBox(height: 16),
        AppButton(
          key: const Key('wyr_online_next'),
          text: iReady
              ? 'Waiting (${readyNext.length}/${s.players.length})'
              : (round >= rounds ? 'See final scores' : 'Next question'),
          width: double.infinity,
          onPressed: iReady || s.busy ? null : () => s.act({'next': true}),
        ),
      ],
    );
  }

  Widget _voteCard({
    required Key key,
    required int index,
    required String text,
    required bool picked,
    required bool disabled,
    required VoidCallback onTap,
  }) {
    final dim = disabled && !picked;
    return Opacity(
      opacity: dim ? 0.55 : 1.0,
      child: Semantics(
        button: true,
        label: 'Option ${index == 0 ? 'A' : 'B'}: $text',
        excludeSemantics: true,
        child: AppCard(
          key: key,
          onTap: disabled ? null : onTap,
          gradientColors: _wyrOptionColors[index],
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.title.copyWith(
                    color: AppPalette.ink,
                    fontSize: 21,
                  ),
                ),
              ),
              if (picked) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppPalette.ink,
                  size: 26,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _revealRow(
    OnlineGameSession s,
    int index,
    String text,
    int count,
    bool winner,
    Map votes,
  ) {
    final voters = <String>[
      for (final p in s.players)
        if ((votes[p['userId']] as num?)?.toInt() == index)
          p['userId'] == s.myUserId
              ? 'You'
              : s.nameOf(p['userId'] as String?),
    ];
    return AppCard(
      gradientColors: winner
          ? _wyrOptionColors[index]
          : const [AppPalette.panel, AppPalette.panel],
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: AppTextStyles.heading.copyWith(
                    color: winner ? AppPalette.ink : AppPalette.cream,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$count',
                key: Key('wyr_online_count_$index'),
                style: AppTextStyles.title.copyWith(
                  color: winner ? AppPalette.ink : AppPalette.cream,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            voters.isEmpty ? 'Nobody' : voters.join(', '),
            style: AppTextStyles.bodyBold.copyWith(
              color: winner ? AppPalette.ink : AppPalette.textSecondary,
            ),
          ),
          if (winner) ...[
            const SizedBox(height: 4),
            Text(
              'Most picked: +1 point',
              style: AppTextStyles.caption.copyWith(color: AppPalette.ink),
            ),
          ],
        ],
      ),
    );
  }

  Widget _finalScores(OnlineGameSession s) {
    final scores = (s.state['scores'] as Map?) ?? const {};
    final ranked = [...s.players]
      ..sort((a, b) {
        final sa = (scores[a['userId']] as num?)?.toInt() ?? 0;
        final sb = (scores[b['userId']] as num?)?.toInt() ?? 0;
        return sb.compareTo(sa);
      });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(
          child: ResultBanner(
            session: s,
            textKey: const Key('wyr_online_result'),
          ),
        ),
        const SizedBox(height: 14),
        for (final p in ranked)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      p['userId'] == s.myUserId
                          ? 'You'
                          : s.nameOf(p['userId'] as String?),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.heading,
                    ),
                  ),
                  Text(
                    '${(scores[p['userId']] as num?)?.toInt() ?? 0}',
                    style: AppTextStyles.title.copyWith(
                      color: AppPalette.confetti,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

