import 'package:flutter/material.dart';
import '../services/notifications.dart';
import '../services/api.dart';
import '../services/notification_center.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = false;
  bool _showAll = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    NotificationCenter.unreadCount.addListener(_onNotifChanged);
  }

  void _onNotifChanged() {
    // refresh list when global unread count changes (incoming or deletions)
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      // ensure server-side cleanup runs for content notifications before fetching
      if (!_showAll) {
        try {
          // fetch current content ids from public content endpoint (no admin auth required)
          final contentRes = await Api.get('/content');
          final items = contentRes['items'] as List<dynamic>;
          final keepIds = items
              .map((e) => e['id']?.toString())
              .where((id) => id != null)
              .toList();
          try {
            await NotificationsService.cleanup(
                keepIds: List<String>.from(keepIds));
          } catch (_) {}
        } catch (_) {}
      }
      var list = await NotificationsService.list();
      // Also merge any published content from admin content list so newly created content
      // appears immediately even if a notification entry hasn't been persisted yet.
      try {
        final contentRes = await Api.get('/content');
        final contentItems = (contentRes['items'] as List<dynamic>?) ?? [];
        final contentNotifs = contentItems
            .where((c) => c != null && (c['published'] == true))
            .map((c) {
          return {
            'id': c['id'],
            'type': 'content',
            'contentId': c['id'],
            'title': c['title'] ?? '',
            'body': c['body'] ?? '',
            'imageUrl': c['imageUrl'],
            'caption': c['caption'],
            'pinned': c['pinned'] == true,
            'startAt': c['startAt'],
            'endAt': c['endAt'],
            'createdAt': c['updatedAt'] ??
                c['createdAt'] ??
                DateTime.now().toIso8601String()
          };
        }).toList();
        // merge contentNotifs into list, preferring existing notifications if present
        final merged = <Map<String, dynamic>>[];
        final seen = <String>{};
        for (final n in list) {
          merged.add(n);
          final key = (n['contentId'] ?? n['id'] ?? '').toString();
          if (key.isNotEmpty) seen.add(key);
        }
        for (final cn in contentNotifs) {
          final key = (cn['contentId'] ?? cn['id'] ?? '').toString();
          if (key.isEmpty) continue;
          if (!seen.contains(key)) merged.add(cn);
        }
        list = merged;
      } catch (_) {
        // ignore admin content merge if admin endpoint not accessible
      }
      // filter by optional display interval startAt/endAt
      final now = DateTime.now().toUtc();
      List<Map<String, dynamic>> filtered;
      if (_showAll) {
        // include all except expired (endAt in past); mark upcoming items
        filtered = List<Map<String, dynamic>>.from(list).where((it) {
          try {
            final e = it['endAt'] != null
                ? DateTime.parse(it['endAt']).toUtc()
                : null;
            if (e != null && now.isAfter(e)) {
              return false; // expired -> exclude even in showAll
            }
          } catch (_) {}
          return true;
        }).map((it) {
          try {
            final s = it['startAt'] != null
                ? DateTime.parse(it['startAt']).toUtc()
                : null;
            if (s != null && now.isBefore(s)) {
              final copy = Map<String, dynamic>.from(it);
              copy['upcoming'] = true;
              return copy;
            }
          } catch (_) {}
          return it;
        }).toList();
      } else {
        // Only show admin-created content notifications by default (include reminders)
        final onlyContent = list
            .where((it) =>
                it['type'] == 'content' || it['type'] == 'content_reminder')
            .toList();
        filtered = onlyContent.where((it) {
          try {
            final s = it['startAt'] != null
                ? DateTime.parse(it['startAt']).toUtc()
                : null;
            final e = it['endAt'] != null
                ? DateTime.parse(it['endAt']).toUtc()
                : null;
            // hide items outside interval
            if (s != null && now.isBefore(s)) return false;
            if (e != null && now.isAfter(e)) return false;
            // hide items without meaningful detail (no title and no body)
            final title = (it['title'] ?? '').toString().trim();
            final body = (it['body'] ?? '').toString().trim();
            final message =
                (it['message'] ?? it['text'] ?? '').toString().trim();
            if (title.isEmpty && body.isEmpty && message.isEmpty) return false;
          } catch (err) {
            // if parse fails, include the item
          }
          return true;
        }).toList();
        // deduplicate by contentId (keep newest per content)
        final map = <String, Map<String, dynamic>>{};
        for (final it in filtered) {
          final key = (it['contentId'] ?? it['id'] ?? '').toString();
          if (key.isEmpty) continue;
          final existing = map[key];
          if (existing == null) {
            map[key] = it;
          } else {
            final a = (it['createdAt'] ?? it['updatedAt'] ?? '').toString();
            final b = (existing['createdAt'] ?? existing['updatedAt'] ?? '')
                .toString();
            try {
              final da = DateTime.parse(a);
              final db = DateTime.parse(b);
              if (da.isAfter(db)) map[key] = it;
            } catch (_) {
              if (a.compareTo(b) > 0) map[key] = it;
            }
          }
        }
        filtered = map.values.toList();
      }
      // sort pinned items first, then newest
      filtered.sort((a, b) {
        final pa = (a['pinned'] == true) ? 1 : 0;
        final pb = (b['pinned'] == true) ? 1 : 0;
        if (pa != pb) return pb - pa; // pinned first
        return (b['createdAt'] ?? '')
            .toString()
            .compareTo((a['createdAt'] ?? '').toString());
      });
      setState(() {
        _items = filtered;
        _error = null;
        // update global unread count
        final unread = filtered.where((n) => n['read'] != true).length;
        NotificationCenter.unreadCount.value = unread;
      });
    } catch (e) {
      setState(() {
        _items = [];
        _error = e.toString();
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: _load,
          ),
          IconButton(
            tooltip: 'Mark all read',
            icon: const Icon(Icons.done_all),
            onPressed: () async {
              // mark all unread as read
              final unreadIds = _items
                  .where((n) => n['read'] != true)
                  .map((n) => n['id']?.toString())
                  .where((id) => id != null)
                  .toList();
              if (unreadIds.isEmpty) return;
              final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                        title: const Text('Mark all as read'),
                        content: Text(
                            'Mark ${unreadIds.length} notifications as read?'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel')),
                          TextButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Yes')),
                        ],
                      ));
              if (ok != true) return;
              try {
                for (final id in unreadIds) {
                  try {
                    await NotificationsService.markRead(id!);
                  } catch (_) {}
                }
                await NotificationCenter.refresh();
                await _load();
              } catch (_) {}
            },
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'show_all') {
                setState(() => _showAll = !_showAll);
                _load();
              }
            },
            itemBuilder: (ctx) => [
              PopupMenuItem(
                value: 'show_all',
                child: Row(
                  children: [
                    Checkbox(value: _showAll, onChanged: (_) {}),
                    const SizedBox(width: 8),
                    const Text('Show all (ignore intervals)')
                  ],
                ),
              )
            ],
          )
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text('Failed to load: $_error'))
              : _items.isEmpty
                  ? Center(child: Text('No notifications'))
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView.separated(
                        itemCount: _items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (ctx, i) {
                          final it = _items[i];
                          final title = it['title']?.toString() ?? '';
                          final body = it['body']?.toString() ?? '';
                          final image = it['imageUrl']?.toString();
                          final caption = it['caption']?.toString() ?? '';
                          final when = it['createdAt']?.toString() ?? '';
                          final start = it['startAt']?.toString();
                          final end = it['endAt']?.toString();
                          final minutesRemaining =
                              it['minutesRemaining']?.toString();
                          final subtitleParts = <String>[];
                          if (caption.isNotEmpty) subtitleParts.add(caption);
                          if (body.isNotEmpty) subtitleParts.add(body);
                          if (minutesRemaining != null) {
                            subtitleParts
                                .add('Expiring in ${minutesRemaining}m');
                          } else if (start != null || end != null) {
                            final startStr = start ?? '—';
                            final endStr = end ?? '—';
                            subtitleParts.add('Visible: $startStr → $endStr');
                          }
                          final subtitle = subtitleParts.join('\n');
                          final upcoming = it['upcoming'] == true;
                          final isRead = it['read'] == true;
                          return InkWell(
                            onTap: () async {
                              final id = it['id']?.toString();
                              await showModalBottomSheet(
                                  context: context,
                                  isScrollControlled: true,
                                  backgroundColor:
                                      Theme.of(context).scaffoldBackgroundColor,
                                  shape: const RoundedRectangleBorder(
                                      borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(12))),
                                  builder: (ctx) {
                                    return DraggableScrollableSheet(
                                      expand: false,
                                      initialChildSize: 0.6,
                                      minChildSize: 0.3,
                                      maxChildSize: 0.95,
                                      builder: (_, controller) {
                                        return SingleChildScrollView(
                                          controller: controller,
                                          child: Padding(
                                            padding: const EdgeInsets.all(16),
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                if (image != null)
                                                  ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            8),
                                                    child: Image.network(image,
                                                        width: double.infinity,
                                                        height: 180,
                                                        fit: BoxFit.cover,
                                                        errorBuilder: (_, __,
                                                                ___) =>
                                                            const SizedBox()),
                                                  ),
                                                const SizedBox(height: 12),
                                                Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Expanded(
                                                        child: Text(title,
                                                            style: Theme.of(
                                                                    context)
                                                                .textTheme
                                                                .titleLarge)),
                                                    if (it['pinned'] == true)
                                                      const Padding(
                                                        padding:
                                                            EdgeInsets.only(
                                                                left: 8.0),
                                                        child: Icon(Icons
                                                            .push_pin_outlined),
                                                      )
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                Wrap(
                                                  spacing: 8,
                                                  runSpacing: 6,
                                                  children: [
                                                    if (it['pinned'] == true)
                                                      Chip(
                                                        label: const Text(
                                                            'Pinned'),
                                                        backgroundColor:
                                                            Colors.blue[50],
                                                      ),
                                                    if (it['type'] ==
                                                        'content_reminder')
                                                      Chip(
                                                        label: Text(minutesRemaining !=
                                                                null
                                                            ? 'Expiring in ${minutesRemaining}m'
                                                            : 'Expiring soon'),
                                                        backgroundColor:
                                                            Colors.orange[50],
                                                      ),
                                                    if (start != null &&
                                                        DateTime.tryParse(start)
                                                                ?.isAfter(DateTime
                                                                    .now()) ==
                                                            true)
                                                      Chip(
                                                        label: const Text(
                                                            'Scheduled'),
                                                        backgroundColor:
                                                            Colors.yellow[50],
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 12),
                                                if (caption.isNotEmpty)
                                                  Text(caption,
                                                      style: TextStyle(
                                                          fontStyle:
                                                              FontStyle.italic,
                                                          color:
                                                              Theme.of(context)
                                                                  .textTheme
                                                                  .bodyMedium
                                                                  ?.color)),
                                                if (caption.isNotEmpty)
                                                  const SizedBox(height: 8),
                                                if (body.isNotEmpty)
                                                  Text(body,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodyLarge),
                                                const SizedBox(height: 16),
                                                if (start != null ||
                                                    end != null)
                                                  Text(
                                                      'Visible: ${start ?? '—'} → ${end ?? '—'}',
                                                      style: const TextStyle(
                                                          color: Colors.grey)),
                                                const SizedBox(height: 18),
                                                Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.end,
                                                  children: [
                                                    TextButton(
                                                        onPressed: () =>
                                                            Navigator.pop(ctx),
                                                        child: const Text(
                                                            'Close')),
                                                    if (!isRead)
                                                      ElevatedButton(
                                                          onPressed: () async {
                                                            if (id != null) {
                                                              try {
                                                                await NotificationsService
                                                                    .markRead(
                                                                        id);
                                                                NotificationCenter
                                                                    .markReadLocally(
                                                                        id);
                                                              } catch (_) {}
                                                            }
                                                            Navigator.pop(ctx);
                                                            _load();
                                                          },
                                                          child: const Text(
                                                              'Mark read'))
                                                  ],
                                                )
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    );
                                  });
                            },
                            child: upcoming
                                ? ListTile(
                                    title: Text(
                                        'Visible: ${start ?? '—'} → ${end ?? '—'}'),
                                    leading: const Icon(Icons.schedule),
                                    trailing: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(when,
                                            style:
                                                const TextStyle(fontSize: 11)),
                                        if (isRead)
                                          const Icon(Icons.check,
                                              size: 14, color: Colors.green)
                                      ],
                                    ),
                                  )
                                : ListTile(
                                    isThreeLine: subtitleParts.length > 1,
                                    leading: image != null
                                        ? ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: Image.network(image,
                                                width: 56,
                                                height: 56,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    const Icon(Icons.image)),
                                          )
                                        : Stack(
                                            alignment: Alignment.topRight,
                                            children: [
                                              const Icon(Icons.notifications),
                                              if (!isRead)
                                                Positioned(
                                                  right: -2,
                                                  top: -2,
                                                  child: Container(
                                                    width: 8,
                                                    height: 8,
                                                    decoration: BoxDecoration(
                                                      color: Colors.red,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                                )
                                            ],
                                          ),
                                    title: Row(children: [
                                      Expanded(
                                          child: Text(title,
                                              style: TextStyle(
                                                  fontWeight: isRead
                                                      ? FontWeight.normal
                                                      : FontWeight.bold))),
                                      if (it['pinned'] == true)
                                        const Padding(
                                          padding: EdgeInsets.only(left: 8.0),
                                          child: Icon(Icons.push_pin, size: 14),
                                        )
                                    ]),
                                    subtitle: Text(subtitle),
                                    trailing: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(when,
                                            style:
                                                const TextStyle(fontSize: 11)),
                                        if (isRead)
                                          const Icon(Icons.check,
                                              size: 14, color: Colors.green)
                                      ],
                                    ),
                                  ),
                          );
                        },
                      ),
                    ),
    );
  }

  @override
  void dispose() {
    try {
      NotificationCenter.unreadCount.removeListener(_onNotifChanged);
    } catch (_) {}
    super.dispose();
  }
}
