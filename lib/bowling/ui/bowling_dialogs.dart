import 'package:flutter/material.dart';
import '../models/bowling_models.dart';

class BowlingRulesDialog extends StatelessWidget {
  const BowlingRulesDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF161B26),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0x354A90E2), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0x253B82F6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('🎳', style: TextStyle(fontSize: 22)),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Ten-Pin Bowling Rules',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white70),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ruleRow(
              '🎳',
              'Match Structure',
              '4 frames per player. Each frame gives up to 2 rolls to knock down all 10 pins.',
            ),
            const SizedBox(height: 12),
            _ruleRow(
              '⚡',
              'Strike (X)',
              'Knock all 10 pins on Roll 1! Scores 10 + the pins knocked on the NEXT 2 rolls.',
            ),
            const SizedBox(height: 12),
            _ruleRow(
              '🎯',
              'Spare (/)',
              'Clear remaining pins on Roll 2! Scores 10 + the pins knocked on the NEXT 1 roll.',
            ),
            const SizedBox(height: 12),
            _ruleRow(
              '🌟',
              'Final 4th Frame',
              'A strike or spare earns bonus rolls (up to 3 rolls total in Frame 4). Maximum perfect score is 120 points!',
            ),
            const SizedBox(height: 12),
            _ruleRow(
              '👆',
              'Controls',
              'Drag back & swipe forward! Swipe direction sets aim, speed sets power, and curving horizontally adds hook spin.',
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                padding: const EdgeInsets.symmetric(vertical: 13),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Got It!',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ruleRow(String icon, String title, String description) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(icon, style: const TextStyle(fontSize: 16)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Color(0xFF93C5FD),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                description,
                style: const TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 12,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class BowlingPauseDialog extends StatelessWidget {
  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onExit;

  const BowlingPauseDialog({
    super.key,
    required this.onResume,
    required this.onRestart,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF161B26),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Color(0x354A90E2), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Match Paused',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 22),
            _actionButton(
              label: 'Resume Match',
              icon: Icons.play_arrow_rounded,
              color: const Color(0xFF2563EB),
              onTap: onResume,
            ),
            const SizedBox(height: 10),
            _actionButton(
              label: 'Restart Match',
              icon: Icons.refresh_rounded,
              color: const Color(0xFF334155),
              onTap: onRestart,
            ),
            const SizedBox(height: 10),
            _actionButton(
              label: 'Exit to Menu',
              icon: Icons.exit_to_app_rounded,
              color: const Color(0xFF334155),
              onTap: onExit,
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 20),
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}

class BowlingGameOverDialog extends StatelessWidget {
  final List<BowlingPlayer> players;
  final VoidCallback onPlayAgain;
  final VoidCallback onExit;

  const BowlingGameOverDialog({
    super.key,
    required this.players,
    required this.onPlayAgain,
    required this.onExit,
  });

  @override
  Widget build(BuildContext context) {
    final p1 = players[0];
    final p2 = players[1];
    final s1 = p1.totalScore;
    final s2 = p2.totalScore;

    final bool isTie = s1 == s2;
    final BowlingPlayer winner = s1 >= s2 ? p1 : p2;

    return Dialog(
      backgroundColor: const Color(0xFF161B26),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: Color(0x4560A5FA), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0x253B82F6),
              ),
              child: const Text('🏆', style: TextStyle(fontSize: 36)),
            ),
            const SizedBox(height: 12),
            Text(
              isTie ? 'MATCH TIED!' : '${winner.name.toUpperCase()} WINS!',
              style: const TextStyle(
                color: Color(0xFFFBBF24),
                fontSize: 20,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF0F172A),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0x25FFFFFF)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _scoreCard(p1, s1, isWinner: !isTie && winner == p1),
                  Container(width: 1, height: 48, color: const Color(0x25FFFFFF)),
                  _scoreCard(p2, s2, isWinner: !isTie && winner == p2),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0x40FFFFFF)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: onExit,
                    child: const Text('Exit'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: onPlayAgain,
                    child: const Text(
                      'Play Again',
                      style: TextStyle(fontWeight: FontWeight.bold),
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

  Widget _scoreCard(BowlingPlayer player, int score, {required bool isWinner}) {
    return Column(
      children: [
        Text(
          player.name,
          style: TextStyle(
            color: isWinner ? const Color(0xFF93C5FD) : Colors.white70,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          score.toString(),
          style: TextStyle(
            color: isWinner ? const Color(0xFFFBBF24) : Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w900,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${player.strikesCount}X · ${player.sparesCount}/',
          style: const TextStyle(
            color: Color(0xFF64748B),
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
