import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../widgets/app_drawer.dart';
import '../services/auth.dart';
import '../services/api.dart';
import '../tailwind.dart';

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});
  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  final AuthService _auth = AuthService.instance;
  bool _loading = true;
  List<Map<String, dynamic>> _fav = [];
  String? _error;
  String _sort = 'manual';

  @override
  void initState() {
    super.initState();
    _auth.init().then((_) => _load());
    _auth.addListener(_onAuth);
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    super.dispose();
  }

  void _onAuth() => _load();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_auth.isLoggedIn && _auth.user != null) {
        // load from backend saved facilities
        final id = _auth.user?['id'] ?? _auth.user?['_id'];
        if (id == null) throw Exception('No user id');
        final res = await Api.get('/users/$id/saved');
        final list = (res['saved'] as List<dynamic>?) ?? [];
        setState(() => _fav =
            list.map((e) => Map<String, dynamic>.from(e as Map)).toList());
        return;
      }

      // fallback to local favorites
      final p = await SharedPreferences.getInstance();
      final s = p.getString('favorites');
      if (s != null) {
        final list = (jsonDecode(s) as List<dynamic>)
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
        setState(() => _fav = list);
      } else {
        setState(() => _fav = []);
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _removeAt(int i) async {
    final item = _fav[i];
    try {
      if (_auth.isLoggedIn && _auth.user != null) {
        final id = _auth.user?['id'] ?? _auth.user?['_id'];
        final fid = item['_id'] ?? item['id'];
        if (id == null || fid == null) throw Exception('Missing ids');
        await Api.delete('/users/$id/saved/$fid');
        await _load();
        return;
      }

      // local fallback
      _fav.removeAt(i);
      final p = await SharedPreferences.getInstance();
      await p.setString('favorites', jsonEncode(_fav));
      setState(() {});
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  bool _isFavoritedById(dynamic fid) {
    if (fid == null) return false;
    return _fav.any((f) {
      final id = f['_id'] ?? f['id'];
      return id != null && id.toString() == fid.toString();
    });
  }

  Future<void> _addFavorite(Map<String, dynamic> facility) async {
    try {
      final fid = facility['_id'] ?? facility['id'];
      if (fid == null) throw Exception('Missing facility id');
      if (_isFavoritedById(fid)) return; // already saved

      if (_auth.isLoggedIn && _auth.user != null) {
        final id = _auth.user?['id'] ?? _auth.user?['_id'];
        if (id == null) throw Exception('Missing user id');
        await Api.post('/users/$id/saved', {'facilityId': fid});
        await _load();
        return;
      }

      // local fallback: try to fetch full facility details before saving
      Map<String, dynamic> toSave = facility;
      try {
        final res = await Api.get('/facilities/$fid');
        // API may return facility directly or { ... }
        if (res is Map && res.containsKey('name')) {
          toSave = Map<String, dynamic>.from(res);
        } else if (res is Map && res['facility'] is Map) {
          toSave = Map<String, dynamic>.from(res['facility']);
        }
      } catch (_) {
        // ignore, keep original minimal facility
      }

      _fav.add(toSave);
      final p = await SharedPreferences.getInstance();
      await p.setString('favorites', jsonEncode(_fav));
      setState(() {});
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _openAddFavoriteSheet() async {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) {
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: _AddFavoriteSheet(
                existing: _fav,
                onAdd: (f) async {
                  await _addFavorite(f);
                }),
          );
        });
  }

  void _call(String? n) {
    if (n == null || n.isEmpty) return;
    launchUrlString('tel:$n');
  }

  void _open(Map<String, dynamic> f) {
    final loc = f['location'];
    // record a view for analytics (best-effort)
    try {
      final fid = f['_id'] ?? f['id'];
      if (fid != null) {
        Api.post('/facilities/$fid/view', {}).then((res) {
          try {
            if (res['viewsTotal'] != null) f['viewsTotal'] = res['viewsTotal'];
            if (res['lastViewedAt'] != null) {
              f['lastViewedAt'] = res['lastViewedAt'];
            }
            setState(() {});
          } catch (_) {}
        }).catchError((_) {});
      }
    } catch (_) {}
    if (loc is Map &&
        loc['coordinates'] is List &&
        (loc['coordinates'] as List).length >= 2) {
      final lat = loc['coordinates'][1];
      final lng = loc['coordinates'][0];
      final url = 'https://www.google.com/maps/search/?api=1&query=$lat,$lng';
      launchUrlString(url);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppDrawer(),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'favorites_add_fab',
        icon: const Icon(Icons.add),
        label: const Text('Add favorite'),
        onPressed: _openAddFavoriteSheet,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Row(children: [
              const Expanded(
                  child: Text('Favorites',
                      style: TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold))),
              PopupMenuButton<String>(
                onSelected: (v) {
                  setState(() => _sort = v);
                  // local sort
                  if (v == 'most_viewed') {
                    _fav.sort((a, b) =>
                        (b['viewsTotal'] ?? 0).compareTo(a['viewsTotal'] ?? 0));
                  } else if (v == 'top_rated') {
                    _fav.sort((a, b) => (b['averageRating'] ?? 0)
                        .compareTo(a['averageRating'] ?? 0));
                  } else if (v == 'recent') {
                    _fav.sort((a, b) {
                      final da = a['lastViewedAt'] != null
                          ? DateTime.tryParse(a['lastViewedAt'].toString())
                          : null;
                      final db = b['lastViewedAt'] != null
                          ? DateTime.tryParse(b['lastViewedAt'].toString())
                          : null;
                      if (da == null && db == null) return 0;
                      if (da == null) return 1;
                      if (db == null) return -1;
                      return db.compareTo(da);
                    });
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'manual', child: Text('Manual')),
                  const PopupMenuItem(
                      value: 'most_viewed', child: Text('Sort: Most viewed')),
                  const PopupMenuItem(
                      value: 'top_rated', child: Text('Sort: Top rated')),
                  const PopupMenuItem(
                      value: 'recent', child: Text('Sort: Recently viewed')),
                ],
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8.0),
                  child: Icon(Icons.sort),
                ),
              )
            ]),
            const SizedBox(height: 8),
            Expanded(
              child: _fav.isEmpty
                  ? const Center(child: Text('No favorites yet'))
                  : ListView.separated(
                      itemCount: _fav.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final f = _fav[i];
                        final phone = (f['phone'] ?? '') as String? ?? '';
                        final type = (f['type'] ?? '').toString();
                        final views = (f['viewsTotal'] ?? 0) as int;
                        final avg = (f['averageRating'] ?? 0).toString();
                        final last = f['lastViewedAt']?.toString();
                        return ListTile(
                          leading: Stack(
                            alignment: Alignment.topRight,
                            children: [
                              CircleAvatar(
                                  child: Icon(type.toLowerCase() == 'hospital'
                                      ? Icons.local_hospital
                                      : Icons.local_pharmacy)),
                              const Positioned(
                                  right: 0,
                                  top: 0,
                                  child: Icon(Icons.star,
                                      color: Colors.amber, size: 14))
                            ],
                          ),
                          title: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(f['name'] ?? 'Unknown'),
                              const SizedBox(height: 4),
                              Row(children: [
                                Text(
                                  'ID: ${f['_id'] ?? f['id'] ?? '-'}',
                                  style: TextStyle(
                                      fontSize: 12, color: Colors.grey[600]),
                                ),
                                const SizedBox(width: 12),
                                Icon(Icons.remove_red_eye,
                                    size: 14, color: Colors.grey[600]),
                                const SizedBox(width: 4),
                                Text('$views',
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey[600])),
                                const SizedBox(width: 12),
                                Icon(Icons.star, size: 14, color: Colors.amber),
                                const SizedBox(width: 4),
                                Text(avg,
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey[600])),
                              ]),
                            ],
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(f['address'] ?? ''),
                              if (last != null)
                                Text('Last viewed: $last',
                                    style: TextStyle(
                                        fontSize: 12, color: Colors.grey[600])),
                            ],
                          ),
                          trailing:
                              Row(mainAxisSize: MainAxisSize.min, children: [
                            IconButton(
                                icon: const Icon(Icons.call),
                                onPressed: () => _call(phone)),
                            IconButton(
                                icon: const Icon(Icons.thumb_up),
                                tooltip: 'Rate',
                                onPressed: () async {
                                  // rate dialog
                                  final rating = await showDialog<int>(
                                      context: context,
                                      builder: (_) {
                                        int selected = 5;
                                        return AlertDialog(
                                          title: const Text('Rate facility'),
                                          content: StatefulBuilder(
                                              builder: (ctx, setState) {
                                            return Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children:
                                                    List.generate(5, (idx) {
                                                  final v = idx + 1;
                                                  return IconButton(
                                                      onPressed: () => setState(
                                                          () => selected = v),
                                                      icon: Icon(
                                                          v <= selected
                                                              ? Icons.star
                                                              : Icons
                                                                  .star_border,
                                                          color: Colors.amber));
                                                }));
                                          }),
                                          actions: [
                                            TextButton(
                                                onPressed: () => Navigator.pop(
                                                    context, null),
                                                child: const Text('Cancel')),
                                            TextButton(
                                                onPressed: () => Navigator.pop(
                                                    context, selected),
                                                child: const Text('Submit')),
                                          ],
                                        );
                                      });
                                  if (rating != null) {
                                    try {
                                      final fid = f['_id'] ?? f['id'];
                                      if (fid != null) {
                                        final res = await Api.post(
                                            '/facilities/$fid/rate',
                                            {'rating': rating});
                                        if (res['averageRating'] != null) {
                                          f['averageRating'] =
                                              res['averageRating'];
                                        }
                                        if (res['ratingCount'] != null) {
                                          f['ratingCount'] = res['ratingCount'];
                                        }
                                        setState(() {});
                                      }
                                    } catch (e) {}
                                  }
                                }),
                            IconButton(
                                icon: const Icon(Icons.delete),
                                onPressed: () => _removeAt(i)),
                          ]),
                          onTap: () => _open(f),
                        );
                      },
                    ),
            )
          ]),
        ),
      ),
    );
  }
}

// === Add Favorite Sheet ===
class _AddFavoriteSheet extends StatefulWidget {
  final List<Map<String, dynamic>>? existing;
  final Future<void> Function(Map<String, dynamic>) onAdd;
  const _AddFavoriteSheet({this.existing, required this.onAdd});

  @override
  State<_AddFavoriteSheet> createState() => _AddFavoriteSheetState();
}

class _AddFavoriteSheetState extends State<_AddFavoriteSheet> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _items = [];
  String _query = '';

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
      final res = await Api.get('/facilities');
      // API may return { items: [...] } or raw list; handle both safely
      List<dynamic> list = [];
      if (res is List) {
        list = res;
      } else if (res is Map) {
        if (res['items'] is List) {
          list = res['items'];
        } else if (res['facilities'] is List)
          list = res['facilities'];
        else {
          // If API returned an object that's actually a facility, wrap it
          // but prefer an array-shaped response
        }
      }
      // Normalize to list of maps
      _items = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (e) {
      _error = 'Failed to fetch facilities';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool _isFavorited(Map<String, dynamic> f) {
    final fid = f['_id'] ?? f['id'];
    if (fid == null) return false;
    final existing = widget.existing ?? [];
    return existing.any((e) {
      final id = e['_id'] ?? e['id'];
      return id != null && id.toString() == fid.toString();
    });
  }

  Future<void> _handleAdd(Map<String, dynamic> f) async {
    try {
      await widget.onAdd(f);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Added to favorites')));
        // update local existing list by refetching using parent behavior
        setState(() {});
      }
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to add: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _items.where((f) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final name = (f['name'] ?? '').toString().toLowerCase();
      final addr = (f['address'] ?? '').toString().toLowerCase();
      return name.contains(q) || addr.contains(q);
    }).toList();

    return SafeArea(
      child: Container(
        height: MediaQuery.of(context).size.height * 0.85,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Expanded(
                  child: Text('Add Favorite',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold))),
              IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close))
            ]),
            const SizedBox(height: 8),
            TextField(
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search facilities'),
              onChanged: (v) => setState(() => _query = v),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(child: Text(_error!))
                      : filtered.isEmpty
                          ? const Center(child: Text('No facilities found'))
                          : ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final f = filtered[i];
                                final type = (f['type'] ?? '').toString();
                                final favorited = _isFavorited(f);
                                return ListTile(
                                  leading: CircleAvatar(
                                      child: Icon(
                                          type.toLowerCase() == 'hospital'
                                              ? Icons.local_hospital
                                              : Icons.local_pharmacy)),
                                  title: Text(f['name'] ?? 'Unknown'),
                                  subtitle: Text(f['address'] ?? ''),
                                  trailing: IconButton(
                                    icon: Icon(
                                        favorited
                                            ? Icons.star
                                            : Icons.star_border,
                                        color: favorited ? Colors.amber : null),
                                    onPressed: favorited
                                        ? null
                                        : () async {
                                            await _handleAdd(f);
                                            // we can keep the list state simple; parent will reload favorites list
                                            setState(() {});
                                          },
                                  ),
                                  onTap: () {
                                    // quick add as well
                                    if (!favorited) _handleAdd(f);
                                  },
                                );
                              },
                            ),
            )
          ],
        ),
      ),
    );
  }
}
