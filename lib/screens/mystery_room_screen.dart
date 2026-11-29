import 'dart:async';

import 'package:flutter/material.dart';

import '../network/network.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import '../ui/state_message.dart';

/// Live text-only Anonymous Mystery Room or Conversation Room backed by
/// `/v1/discover/rooms/:slug/*` and Socket.IO `social:message` / `social:revealed`.
class MysteryRoomScreen extends StatefulWidget {
  final String slug;
  final String title;
  final ApiClient? api;

  const MysteryRoomScreen({
    super.key,
    required this.slug,
    required this.title,
    this.api,
  });

  @override
  State<MysteryRoomScreen> createState() => _MysteryRoomScreenState();
}

class _MysteryRoomScreenState extends State<MysteryRoomScreen> {
  late final ApiClient _api = widget.api ?? ApiClient();
  final _socket = SocketService();
  final _input = TextEditingController();
  final _scroll = ScrollController();

  bool _loading = true;
  bool _sending = false;
  String? _error;
  String _alias = '';
  bool _isAnonymous = true;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _messages = [];
  StreamSubscription? _msgSub;
  StreamSubscription? _revSub;

  @override
  void initState() {
    super.initState();
    _msgSub = _socket.onSocialRoomMessage.listen((data) {
      if (data['slug'] == widget.slug && mounted) {
        setState(() {
          if (!_messages.any((m) => m['id'] == data['id'])) {
            _messages.add(data);
          }
        });
        _scrollToBottom();
      }
    });
    _revSub = _socket.onSocialRevealed.listen((data) {
      if (data['slug'] == widget.slug && mounted) {
        final nick = (data['user'] as Map?)?['nickname'] ?? 'someone';
        _toast('Mutual reveal! You and $nick are now connected in Friends.');
      }
    });
    _join();
  }

  @override
  void dispose() {
    _msgSub?.cancel();
    _revSub?.cancel();
    _socket.leaveSocialRoom(widget.slug);
    _api.leaveDiscoverRoom(widget.slug).catchError((_) {});
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _describe(Object e) => e is ApiException
      ? e.message
      : 'Could not reach the game server. Check your connection and try again.';

  Future<void> _join() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _api.authenticateGuest();
      try {
        final token = await AuthService().getIdToken();
        await _socket.connect(token);
      } catch (_) {}
      final data = await _api.joinDiscoverRoom(widget.slug);
      _socket.joinSocialRoom(widget.slug);
      if (!mounted) return;
      final room = data['room'] as Map? ?? const {};
      setState(() {
        _alias = '${data['alias'] ?? ''}';
        _isAnonymous = room['isAnonymous'] != false;
        _members = (data['members'] as List? ?? const [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        _messages = (data['messages'] as List? ?? const [])
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList();
        _loading = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _describe(e);
        _loading = false;
      });
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      final msg = await _api.sendDiscoverMessage(widget.slug, text);
      _input.clear();
      if (!mounted) return;
      setState(() {
        if (!_messages.any((m) => m['id'] == msg['id'])) {
          _messages.add(msg);
        }
      });
      _scrollToBottom();
    } catch (e) {
      if (mounted) _toast(_describe(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  void _openMemberActions(String alias) {
    if (alias == _alias) return;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppPalette.backgroundElevated,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(alias, style: AppTextStyles.heading),
              subtitle: const Text(
                'Temporary room identity · 18+ text-only',
                style: AppTextStyles.caption,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.handshake_rounded, color: AppPalette.mint),
              title: const Text('Meet Again (Request mutual reveal)'),
              subtitle: const Text(
                'Your real profile stays hidden unless they also accept.',
              ),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  final res = await _api.revealDiscoverMember(widget.slug, alias);
                  if (!mounted) return;
                  if (res['mutual'] == true) {
                    final nick = (res['user'] as Map?)?['nickname'] ?? alias;
                    _toast('Mutual match! Connected with $nick in Friends.');
                  } else {
                    _toast('Reveal request sent to $alias.');
                  }
                } catch (e) {
                  if (mounted) _toast(_describe(e));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.volume_off_rounded),
              title: const Text('Mute'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await _api.muteDiscoverMember(widget.slug, alias);
                  if (mounted) {
                    setState(() {
                      _messages.removeWhere((m) => m['alias'] == alias);
                    });
                    _toast('Muted $alias');
                  }
                } catch (e) {
                  if (mounted) _toast(_describe(e));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.block_rounded, color: AppPalette.danger),
              title: const Text('Report & Block'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await _api.reportDiscoverMember(
                    widget.slug,
                    alias,
                    'harassment',
                    block: true,
                  );
                  if (mounted) {
                    setState(() {
                      _messages.removeWhere((m) => m['alias'] == alias);
                    });
                    _toast('Reported and blocked $alias.');
                  }
                } catch (e) {
                  if (mounted) _toast(_describe(e));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: AppTextStyles.heading),
            if (!_loading && _error == null)
              Text(
                '${_isAnonymous ? "Alias: $_alias" : "You: $_alias"} · ${_members.length} active',
                style: AppTextStyles.caption,
              ),
          ],
        ),
        backgroundColor: AppPalette.backgroundTop,
      ),
      backgroundColor: AppPalette.backgroundBottom,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? StateMessage(
                  icon: Icons.cloud_off_rounded,
                  title: 'Could not join room',
                  body: _error!,
                  actionLabel: 'Try again',
                  onAction: _join,
                )
              : Column(
                  children: [
                    Expanded(
                      child: _messages.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'No messages yet. Say hello — tap any alias to mute, report, or request a mutual reveal.',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyles.caption,
                                ),
                              ),
                            )
                          : ListView.builder(
                              controller: _scroll,
                              padding: const EdgeInsets.all(16),
                              itemCount: _messages.length,
                              itemBuilder: (ctx, i) {
                                final m = _messages[i];
                                final isMe = m['isMe'] == true;
                                final alias = '${m['alias'] ?? 'Player'}';
                                return Align(
                                  alignment: isMe
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: GestureDetector(
                                    onTap: isMe ? null : () => _openMemberActions(alias),
                                    child: Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      constraints: const BoxConstraints(maxWidth: 290),
                                      decoration: BoxDecoration(
                                        color: isMe
                                            ? AppPalette.confetti.withValues(alpha: 0.2)
                                            : AppPalette.glassSurface,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: isMe
                                              ? AppPalette.confetti
                                              : AppPalette.glassBorder,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            isMe ? '$alias (You)' : alias,
                                            style: AppTextStyles.caption.copyWith(
                                              color: isMe
                                                  ? AppPalette.confetti
                                                  : AppPalette.mint,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text('${m['body'] ?? ''}', style: AppTextStyles.body),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const Key('mystery_msg_input'),
                                controller: _input,
                                maxLength: 300,
                                decoration: const InputDecoration(
                                  hintText: 'Write a message...',
                                  counterText: '',
                                ),
                                onSubmitted: (_) => _send(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              key: const Key('mystery_msg_send'),
                              onPressed: _sending ? null : _send,
                              icon: const Icon(Icons.send_rounded),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
