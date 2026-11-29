import 'dart:async';

import 'package:flutter/material.dart';

import '../network/network.dart';
import '../ui/app_palette.dart';
import '../ui/app_text_styles.dart';
import '../ui/state_message.dart';
import 'online_lobby_screen.dart';

/// Persistent, real-time 1-on-1 text chat between two friends.
class DirectMessageScreen extends StatefulWidget {
  final SocialPlayer friend;
  final ApiClient? api;

  const DirectMessageScreen({
    super.key,
    required this.friend,
    this.api,
  });

  @override
  State<DirectMessageScreen> createState() => _DirectMessageScreenState();
}

class _DirectMessageScreenState extends State<DirectMessageScreen> {
  late final ApiClient _api = widget.api ?? ApiClient();
  final _socket = SocketService();
  final _input = TextEditingController();
  final _scroll = ScrollController();

  bool _loading = true;
  bool _sending = false;
  String? _error;
  bool? _online;
  List<Map<String, dynamic>> _messages = [];
  StreamSubscription? _dmSub;
  StreamSubscription? _readSub;
  StreamSubscription? _presenceSub;

  @override
  void initState() {
    super.initState();
    _online = widget.friend.online;
    _dmSub = _socket.onDirectMessage.listen((msg) {
      final sId = msg['senderId'];
      final rId = msg['recipientId'];
      if ((sId == widget.friend.userId || rId == widget.friend.userId) && mounted) {
        setState(() {
          if (!_messages.any((m) => m['id'] == msg['id'])) {
            _messages.add(msg);
          }
        });
        _scrollToBottom();
      }
    });
    _readSub = _socket.onDirectMessageRead.listen((data) {
      if (data['byUserId'] == widget.friend.userId && mounted) {
        setState(() {
          for (final m in _messages) {
            if (m['recipientId'] == widget.friend.userId && m['readAt'] == null) {
              m['readAt'] = data['at'];
            }
          }
        });
      }
    });
    _presenceSub = _socket.onFriendPresence.listen((data) {
      if (data['userId'] == widget.friend.userId && mounted) {
        setState(() => _online = data['online'] as bool?);
      }
    });
    _load();
  }

  @override
  void dispose() {
    _dmSub?.cancel();
    _readSub?.cancel();
    _presenceSub?.cancel();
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

  Future<void> _load() async {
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
      final msgs = await _api.getMessages(widget.friend.userId);
      if (!mounted) return;
      setState(() {
        _messages = msgs;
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
      final msg = await _api.sendMessage(widget.friend.userId, text);
      _input.clear();
      if (!mounted) return;
      setState(() {
        if (!_messages.any((m) => m['id'] == msg['id'])) {
          _messages.add(msg);
        }
      });
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_describe(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusText = _online == true
        ? 'Online now'
        : (_online == false ? 'Offline' : 'Presence hidden');

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.friend.nickname, style: AppTextStyles.heading),
            Text(
              statusText,
              style: AppTextStyles.caption.copyWith(
                color: _online == true ? AppPalette.mint : AppPalette.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Start Party Room',
            icon: const Icon(Icons.celebration_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const OnlineLobbyScreen(initialGame: 'party'),
              ),
            ),
          ),
        ],
        backgroundColor: AppPalette.backgroundTop,
      ),
      backgroundColor: AppPalette.backgroundBottom,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? StateMessage(
                  icon: Icons.cloud_off_rounded,
                  title: 'Can\'t load conversation',
                  body: _error!,
                  actionLabel: 'Try again',
                  onAction: _load,
                )
              : Column(
                  children: [
                    Expanded(
                      child: _messages.isEmpty
                          ? Center(
                              child: Text(
                                'Say hello to ${widget.friend.nickname}!',
                                style: AppTextStyles.caption,
                              ),
                            )
                          : ListView.builder(
                              controller: _scroll,
                              padding: const EdgeInsets.all(16),
                              itemCount: _messages.length,
                              itemBuilder: (ctx, i) {
                                final m = _messages[i];
                                final isIncoming = m['senderId'] == widget.friend.userId;
                                final read = m['readAt'] != null;
                                return Align(
                                  alignment: isIncoming
                                      ? Alignment.centerLeft
                                      : Alignment.centerRight,
                                  child: Container(
                                    margin: const EdgeInsets.only(bottom: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    constraints: const BoxConstraints(maxWidth: 280),
                                    decoration: BoxDecoration(
                                      color: isIncoming
                                          ? AppPalette.glassSurface
                                          : AppPalette.confetti.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: isIncoming
                                            ? AppPalette.glassBorder
                                            : AppPalette.confetti,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text('${m['body'] ?? ''}', style: AppTextStyles.body),
                                        if (!isIncoming)
                                          Padding(
                                            padding: const EdgeInsets.only(top: 4),
                                            child: Text(
                                              read ? '✓✓ Read' : '✓ Sent',
                                              style: AppTextStyles.caption.copyWith(fontSize: 10),
                                            ),
                                          ),
                                      ],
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
                                key: const Key('dm_input'),
                                controller: _input,
                                maxLength: 500,
                                decoration: const InputDecoration(
                                  hintText: 'Message...',
                                  counterText: '',
                                ),
                                onSubmitted: (_) => _send(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              key: const Key('dm_send'),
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
