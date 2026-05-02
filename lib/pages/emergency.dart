import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../widgets/app_drawer.dart';

class EmergencyPage extends StatefulWidget {
  const EmergencyPage({super.key});

  @override
  State<EmergencyPage> createState() => _EmergencyPageState();
}

class _EmergencyPageState extends State<EmergencyPage> {
  bool _sos = false;
  LatLng? _current;
  List<Map<String, dynamic>> _near = [];
  List<Map<String, dynamic>> _allNear = [];
  bool _searching = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _ensurePerm();
    try {
      final p = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      _current = LatLng(p.latitude, p.longitude);
    } catch (_) {
      _current = null;
    }
    await _load();
  }

  Future<void> _ensurePerm() async {
    final s = await Geolocator.checkPermission();
    if (s == LocationPermission.denied) await Geolocator.requestPermission();
  }

  Future<void> _load() async {
    final bases = ['http://10.0.2.2:5000', 'http://localhost:5000'];
    for (final b in bases) {
      try {
        final uri = Uri.parse('$b/api/facilities');
        final r = await http.get(uri).timeout(const Duration(seconds: 6));
        if (r.statusCode == 200) {
          final data = jsonDecode(r.body) as List<dynamic>;
          final list =
              data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          final hospitals = list
              .where((f) =>
                  (f['type'] ?? '').toString().toLowerCase() == 'hospital')
              .toList();
          if (_current != null) {
            for (final f in hospitals) {
              final loc = f['location'];
              if (loc is Map &&
                  loc['coordinates'] is List &&
                  (loc['coordinates'] as List).length >= 2) {
                final c = List.from(loc['coordinates']);
                final lng = (c[0] as num).toDouble();
                final lat = (c[1] as num).toDouble();
                f['distanceKm'] = _distance(
                    _current!.latitude, _current!.longitude, lat, lng);
              }
            }
            hospitals.sort((a, b) => ((a['distanceKm'] as double?) ??
                    double.infinity)
                .compareTo(((b['distanceKm'] as double?) ?? double.infinity)));
          }
          setState(() {
            _allNear = hospitals.cast<Map<String, dynamic>>();
            _near = List<Map<String, dynamic>>.from(_allNear);
          });
          return;
        }
      } catch (_) {}
    }
    setState(() => _near = []);
  }

  void _applySearch(String q) {
    _query = q;
    if (_query.trim().isEmpty) {
      setState(() => _near = List<Map<String, dynamic>>.from(_allNear));
      return;
    }
    final ql = _query.toLowerCase();
    final filtered = _allNear.where((f) {
      final name = (f['name'] ?? '').toString().toLowerCase();
      final addr = (f['address'] ?? '').toString().toLowerCase();
      return name.contains(ql) || addr.contains(ql);
    }).toList();
    setState(() => _near = filtered.cast<Map<String, dynamic>>());
  }

  double _deg2rad(double deg) => deg * (pi / 180.0);
  double _distance(double lat1, double lon1, double lat2, double lon2) {
    const R = 6371;
    final dLat = _deg2rad(lat2 - lat1);
    final dLon = _deg2rad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_deg2rad(lat1)) *
            cos(_deg2rad(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  void _call(String n) => launchUrlString('tel:$n');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AppDrawer(),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              _searching
                  ? Expanded(
                      child: Row(children: [
                      Expanded(
                          child: TextField(
                        autofocus: true,
                        decoration: const InputDecoration(
                          hintText: 'Search hospitals by name or address',
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(
                              vertical: 10, horizontal: 12),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (v) => _applySearch(v),
                      )),
                      IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _applySearch('');
                            setState(() {
                              _searching = false;
                              _query = '';
                            });
                          })
                    ]))
                  : const Text('Emergency',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              Row(children: [
                IconButton(
                    icon: const Icon(Icons.search),
                    tooltip: 'Search',
                    onPressed: () => setState(() => _searching = !_searching)),
                IconButton(icon: const Icon(Icons.refresh), onPressed: _load),
              ])
            ]),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                setState(() => _sos = true);
                showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                            title: const Text('SOS'),
                            content: const Text(
                                'SOS activated — share your location with emergency contacts.'),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('OK'))
                            ]));
              },
              icon: const Icon(Icons.emergency),
              label: const Text('SOS / Panic'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            ),
            const SizedBox(height: 12),
            const Text('Nearest Emergency Hospitals',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Expanded(
              child: _near.isEmpty
                  ? const Center(child: Text('No hospitals found'))
                  : ListView.separated(
                      itemCount: _near.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final f = _near[i];
                        final dist =
                            (f['distanceKm'] as double?)?.toStringAsFixed(2) ??
                                '-';
                        final phone = (f['phone'] ?? '') as String? ?? '';
                        return ListTile(
                          leading: const Icon(Icons.local_hospital,
                              color: Colors.red),
                          title: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(f['name'] ?? 'Unknown'),
                              const SizedBox(height: 4),
                              Text(
                                'ID: ${f['_id'] ?? f['id'] ?? '-'}',
                                style: TextStyle(
                                    fontSize: 12, color: Colors.grey[600]),
                              ),
                            ],
                          ),
                          subtitle: Text('$dist km — ${f['address'] ?? ''}'),
                          trailing: IconButton(
                              icon: const Icon(Icons.call),
                              onPressed:
                                  phone.isNotEmpty ? () => _call(phone) : null),
                          onTap: () {
                            final loc = f['location'];
                            if (loc is Map &&
                                loc['coordinates'] is List &&
                                (loc['coordinates'] as List).length >= 2) {
                              final lat = loc['coordinates'][1];
                              final lng = loc['coordinates'][0];
                              final url =
                                  'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng';
                              launchUrlString(url);
                            }
                          },
                        );
                      },
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}
