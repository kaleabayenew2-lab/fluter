import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:flutter/services.dart';
import 'dart:convert';
import '../services/auth.dart';
import '../services/chat_api.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final AuthService _auth = AuthService.instance;
  List<dynamic> _conversations = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _auth.init().then((_) => _loadConversations());
  }

  Future<void> _loadConversations() async {
    setState(() => _loading = true);
    try {
      final user = _auth.user;
      final id = user?['id'] ?? user?['_id'];
      if (id == null) {
        setState(() => _conversations = []);
        return;
      }
      final msgs = await ChatApi.listByUser(id.toString());
      // group messages by conversationId -> pick latest message and count
      final Map<String, Map<String, dynamic>> map = {};
      for (final m in msgs) {
        final cid = (m['conversationId'] ?? m['from'] ?? m['to'] ?? 'unknown')
            .toString();
        final existing = map[cid];
        final created = m['createdAt'] ?? m['created_at'];
        final ts =
            created != null ? DateTime.tryParse(created.toString()) : null;
        if (existing == null) {
          map[cid] = {'conversationId': cid, 'last': m, 'ts': ts};
        } else {
          final ets = existing['ts'] as DateTime?;
          if (ts != null && (ets == null || ts.isAfter(ets))) {
            existing['last'] = m;
            existing['ts'] = ts;
          }
        }
      }
      final list = map.values.toList()
        ..sort((a, b) {
          final A = a['ts'] as DateTime?;
          final B = b['ts'] as DateTime?;
          if (A == null && B == null) return 0;
          if (A == null) return 1;
          if (B == null) return -1;
          return B.compareTo(A);
        });
      setState(() => _conversations = list);
    } catch (e) {
      // ignore
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Support Chat')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _conversations.isEmpty
              ? const Center(child: Text('No conversations'))
              : ListView.builder(
                  itemCount: _conversations.length,
                  itemBuilder: (c, i) {
                    final item = _conversations[i] as Map<String, dynamic>;
                    final last = item['last'] ?? {};
                    final text = (last['text'] ?? '').toString();
                    final tsRaw = last['createdAt'] ?? last['created_at'];
                    String when = '';
                    try {
                      if (tsRaw != null) {
                        final dt = DateTime.tryParse(tsRaw.toString()) ??
                            DateTime.now();
                        when = DateFormat.yMd().add_jm().format(dt);
                      }
                    } catch (_) {}
                    return ListTile(
                      title: Text('Conversation ${item['conversationId']}'),
                      subtitle: Text(text,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing:
                          Text(when, style: const TextStyle(fontSize: 11)),
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => ConversationPage(
                                id: item['conversationId'].toString())));
                      },
                    );
                  },
                ),
    );
  }
}

class ConversationPage extends StatefulWidget {
  final String id;
  const ConversationPage({required this.id, super.key});

  @override
  State<ConversationPage> createState() => _ConversationPageState();
}

class _ConversationPageState extends State<ConversationPage> {
  final AuthService _auth = AuthService.instance;
  List<dynamic> _messages = [];
  bool _loading = true;
  final TextEditingController _ctrl = TextEditingController();
  final Set<String> _selected = <String>{};
  final ScrollController _listController = ScrollController();

  @override
  void initState() {
    super.initState();
    _auth.init().then((_) => _load());
  }

  @override
  void dispose() {
    try {
      _ctrl.dispose();
    } catch (_) {}
    try {
      _listController.dispose();
    } catch (_) {}
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final msgs = await ChatApi.getConversation(widget.id);
      setState(() => _messages = msgs);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          if (_listController.hasClients) {
            _listController.jumpTo(_listController.position.maxScrollExtent);
          }
        } catch (_) {}
      });
    } catch (e) {
      // ignore
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    final user = _auth.user;
    final id = user?['id'] ?? user?['_id'];
    final headers =
        _auth.token != null ? {'Authorization': 'Bearer ${_auth.token}'} : null;
    final payload = {
      'conversationId': widget.id,
      'from': id ?? 'device',
      'text': text
    };
    try {
      final res = await ChatApi.postMessage(payload, headers: headers);
      _ctrl.clear();
      await _load();
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to send: $e')));
    }
  }

  Widget _buildBubble(Map m, String? myId, {required bool selected}) {
    final from = (m['from'] ?? '').toString();
    final text = (m['text'] ?? '').toString();
    final created = m['createdAt'] ?? m['created_at'];
    String when = '';
    try {
      if (created != null) {
        final dt = DateTime.tryParse(created.toString()) ?? DateTime.now();
        when = DateFormat.Hm().format(dt);
      }
    } catch (_) {}
    // Prefer explicit matching against the logged-in user's id so their messages
    // are reliably shown on the left. Fall back to treating literal 'admin'
    // as the admin (right side).
    final meta = (m['meta'] is Map)
        ? Map<String, dynamic>.from(m['meta'])
        : <String, dynamic>{};
    bool mine = false;
    final user = _auth.user;
    final myIdFromAuth = user?['id'] ?? user?['_id'];
    if (myId != null || myIdFromAuth != null) {
      final sid = (myId ?? myIdFromAuth).toString();
      if (from == sid) {
        mine = true;
      } else {
        // check common meta fields that may contain the user id
        final metaVals = [
          meta['userId'],
          meta['senderId'],
          meta['recipientId'],
          meta['deviceId']
        ];
        for (final v in metaVals) {
          try {
            if (v != null && v.toString() == sid) {
              mine = true;
              break;
            }
          } catch (_) {}
        }
      }
    } else {
      // No logged-in id available: assume anything not literally 'admin' is user
      mine = (from.toLowerCase() != 'admin');
    }

    final mainAlign = mine ? MainAxisAlignment.start : MainAxisAlignment.end;
    final color = mine ? Colors.grey.shade200 : Colors.blue.shade200;
    final radius = mine
        ? const BorderRadius.only(
            topLeft: Radius.circular(12),
            topRight: Radius.circular(12),
            bottomRight: Radius.circular(12))
        : const BorderRadius.only(
            topLeft: Radius.circular(12),
            topRight: Radius.circular(12),
            bottomLeft: Radius.circular(12));

    return Row(
      mainAxisAlignment: mainAlign,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (mine) ...[
          Padding(
            padding: const EdgeInsets.only(left: 12, right: 8, top: 6),
            child: CircleAvatar(
              radius: 14,
              backgroundColor: Theme.of(context).colorScheme.primary,
              child: Text(
                (from.isNotEmpty ? from[0].toUpperCase() : 'U'),
                style: const TextStyle(fontSize: 12, color: Colors.white),
              ),
            ),
          ),
        ],
        Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected ? Colors.yellow.shade100 : color,
            borderRadius: radius,
            border:
                selected ? Border.all(color: Colors.orange, width: 2) : null,
          ),
          child: Column(
            crossAxisAlignment:
                mine ? CrossAxisAlignment.start : CrossAxisAlignment.end,
            children: [
              Text(text, textAlign: mine ? TextAlign.left : TextAlign.right),
              const SizedBox(height: 6),
              // attachments (documents/images)
              Builder(builder: (_) {
                final attRaw = m['attachments'] ??
                    meta['attachments'] ??
                    m['files'] ??
                    meta['files'];
                final List<Map<String, dynamic>> atts = [];
                try {
                  if (attRaw is List) {
                    for (final a in attRaw) {
                      if (a is Map) {
                        atts.add(Map<String, dynamic>.from(a));
                      } else {
                        atts.add({'url': a.toString()});
                      }
                    }
                  }
                } catch (_) {}
                if (atts.isEmpty) return const SizedBox.shrink();
                return Column(
                    crossAxisAlignment: mine
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.end,
                    children: atts.map((att) {
                      final url = att['url'] ?? att['link'] ?? att['path'];
                      final name =
                          (att['name'] ?? att['filename'] ?? url ?? 'Document')
                              .toString();
                      final caption = att['caption'] ?? att['title'] ?? '';
                      return Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: GestureDetector(
                          onTap: url != null
                              ? () async {
                                  try {
                                    await launchUrlString(url.toString());
                                  } catch (_) {}
                                }
                              : null,
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.insert_drive_file,
                                size: 18,
                                color: mine ? Colors.white70 : Colors.black54),
                            const SizedBox(width: 8),
                            Flexible(
                                child: Text(name,
                                    style: TextStyle(
                                        fontSize: 13,
                                        color: mine
                                            ? Colors.white70
                                            : Colors.blue)))
                          ]),
                        ),
                      );
                    }).toList());
              }),
              const SizedBox(height: 6),
              Text(when,
                  textAlign: mine ? TextAlign.left : TextAlign.right,
                  style: const TextStyle(fontSize: 10, color: Colors.black54)),
            ],
          ),
        ),
        if (!mine) ...[
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 12, top: 6),
            child: CircleAvatar(
              radius: 14,
              backgroundColor: Colors.grey[300],
              child: Text(
                (from.isNotEmpty ? from[0].toUpperCase() : '?'),
                style: const TextStyle(fontSize: 12, color: Colors.black87),
              ),
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = _auth.user;
    final myId = user?['id'] ?? user?['_id'];
    return Scaffold(
      appBar: _selected.isNotEmpty
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _selected.clear()),
              ),
              title: Text('${_selected.length} selected'),
              actions: [
                IconButton(
                  tooltip: 'Copy selected',
                  icon: const Icon(Icons.copy),
                  onPressed: _copySelected,
                ),
              ],
            )
          : AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => Navigator.of(context).pop(),
              ),
              title: Text('Conversation ${widget.id}'),
              actions: [
                IconButton(
                  tooltip: 'History',
                  icon: const Icon(Icons.history),
                  onPressed: () {
                    Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const ChatPage()));
                  },
                ),
                IconButton(
                  tooltip: 'Copy conversation',
                  icon: const Icon(Icons.copy),
                  onPressed: _copyConversation,
                )
              ],
            ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _listController,
                    padding: const EdgeInsets.only(top: 8, bottom: 8),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final raw = _messages[i];
                      final m = (raw is Map)
                          ? Map<String, dynamic>.from(raw)
                          : <String, dynamic>{};
                      final id = (m['_id'] ?? m['id'] ?? i).toString();
                      final isSelected = _selected.contains(id);
                      return GestureDetector(
                        onLongPress: () {
                          setState(() {
                            if (_selected.contains(id)) {
                              _selected.remove(id);
                            } else {
                              _selected.add(id);
                            }
                          });
                        },
                        onTap: () {
                          if (_selected.isNotEmpty) {
                            setState(() {
                              if (_selected.contains(id)) {
                                _selected.remove(id);
                              } else {
                                _selected.add(id);
                              }
                            });
                          }
                        },
                        child: _buildBubble(m, myId?.toString(),
                            selected: isSelected),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: TextField(
                        controller: _ctrl,
                        decoration:
                            const InputDecoration(hintText: 'Type a message')),
                  ),
                ),
                IconButton(onPressed: _send, icon: const Icon(Icons.send))
              ],
            ),
          )
        ],
      ),
    );
  }

  Future<void> _copyConversation() async {
    if (_messages.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('No messages to copy')));
      }
      return;
    }
    final buf = StringBuffer();
    for (final item in _messages) {
      // handle different item types robustly
      try {
        if (item is Map) {
          final m = Map<String, dynamic>.from(item);
          final from = (m['from'] ?? '').toString();
          final meta = (m['meta'] is Map)
              ? Map<String, dynamic>.from(m['meta'])
              : <String, dynamic>{};
          final senderName =
              (meta['fullName'] ?? meta['name'] ?? from ?? '').toString();
          final created = m['createdAt'] ?? m['created_at'];
          String when = '';
          if (created != null) {
            try {
              final dt =
                  DateTime.tryParse(created.toString()) ?? DateTime.now();
              when = DateFormat.yMd().add_jm().format(dt);
            } catch (_) {}
          }
          final text = (m['text'] ?? '').toString();
          buf.writeln('[$when] ${senderName.isNotEmpty ? senderName : from}:');
          buf.writeln(text);
          buf.writeln('');
        } else if (item is String) {
          buf.writeln(item);
          buf.writeln('');
        } else {
          // fallback: JSON encode unknown types
          try {
            buf.writeln(jsonEncode(item));
            buf.writeln('');
          } catch (_) {}
        }
      } catch (_) {
        // continue on errors
      }
    }
    final finalText = buf.toString().trim();
    if (finalText.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Nothing to copy')));
      }
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: finalText));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Conversation copied to clipboard')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Copy failed: $e')));
      }
    }
  }

  Future<void> _copySelected() async {
    if (_selected.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No messages selected')));
      }
      return;
    }
    final buf = StringBuffer();
    for (final raw in _messages) {
      try {
        if (raw is Map) {
          final m = Map<String, dynamic>.from(raw);
          final id = (m['_id'] ?? m['id']).toString();
          if (!_selected.contains(id)) continue;
          final from = (m['from'] ?? '').toString();
          final meta = (m['meta'] is Map)
              ? Map<String, dynamic>.from(m['meta'])
              : <String, dynamic>{};
          final senderName =
              (meta['fullName'] ?? meta['name'] ?? from ?? '').toString();
          final created = m['createdAt'] ?? m['created_at'];
          String when = '';
          if (created != null) {
            try {
              final dt =
                  DateTime.tryParse(created.toString()) ?? DateTime.now();
              when = DateFormat.yMd().add_jm().format(dt);
            } catch (_) {}
          }
          final text = (m['text'] ?? '').toString();
          buf.writeln('[$when] ${senderName.isNotEmpty ? senderName : from}:');
          buf.writeln(text);
          buf.writeln('');
        }
      } catch (_) {}
    }
    final finalText = buf.toString().trim();
    if (finalText.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Selected messages empty')));
      }
      return;
    }
    try {
      await Clipboard.setData(ClipboardData(text: finalText));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Selected messages copied')));
      }
      setState(() => _selected.clear());
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Copy failed: $e')));
      }
    }
  }
}
