import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../widgets/app_drawer.dart';
import '../services/api.dart';
import '../services/auth.dart';

class SavedFacilitiesPage extends StatefulWidget {
  const SavedFacilitiesPage({super.key});
  @override
  State<SavedFacilitiesPage> createState() => _SavedFacilitiesPageState();
}

class _SavedFacilitiesPageState extends State<SavedFacilitiesPage> {
  final AuthService _auth = AuthService.instance;
  bool _loading = true;
  List<dynamic> _items = [];
  String? _error;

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
      final id = _auth.user?['id'];
      if (id == null) throw Exception('No user id');
      final res = await Api.get('/users/$id/saved');
      setState(() => _items = res['saved'] ?? []);
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _remove(String fid) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final id = _auth.user?['id'];
      if (id == null) throw Exception('No user id');
      final res = await Api.delete('/users/$id/saved/$fid');
      setState(() => _items = res['saved'] ?? []);
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      setState(() => _loading = false);
    }
  }

  void _call(String? n) {
    if (n == null || n.isEmpty) return;
    launchUrlString('tel:$n');
  }

  void _open(Map<String, dynamic> f) {
    final loc = f['location'];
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
      appBar: AppBar(title: const Text('Saved Facilities')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(12),
              child: _error != null
                  ? Center(
                      child: Text(_error!,
                          style: const TextStyle(color: Colors.red)))
                  : _items.isEmpty
                      ? const Center(child: Text('No saved facilities'))
                      : ListView.separated(
                          itemCount: _items.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final it = _items[i] as Map<String, dynamic>;
                            final phone = (it['phone'] ?? '') as String? ?? '';
                            final type = (it['type'] ?? '').toString();
                            return ListTile(
                              leading: CircleAvatar(
                                  child: Icon(type.toLowerCase() == 'hospital'
                                      ? Icons.local_hospital
                                      : Icons.local_pharmacy)),
                              title: Text(it['name'] ?? 'Unnamed'),
                              subtitle: Text(it['address'] ?? phone),
                              trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                        icon: const Icon(Icons.call),
                                        onPressed: () => _call(phone)),
                                    IconButton(
                                        icon: const Icon(Icons.delete,
                                            color: Colors.red),
                                        onPressed: () => _remove(
                                            it['_id'] ?? it['id'] ?? '')),
                                  ]),
                              onTap: () => _open(it),
                            );
                          },
                        ),
            ),
    );
  }
}
