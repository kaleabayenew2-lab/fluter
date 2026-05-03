import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:file_picker/file_picker.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import '../services/map_nav.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../widgets/app_drawer.dart';
import '../services/auth.dart';
import 'emergency.dart';
import 'chat.dart';
import '../tailwind.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  HomePageState createState() => HomePageState();
}

class HomePageState extends State<HomePage> {
  LatLng? _currentLocation;
  List<Map<String, dynamic>> _all = [];
  List<Map<String, dynamic>> _filtered = [];
  final TextEditingController _search = TextEditingController();
  bool _loading = true;
  Map<String, String>? _selectedTip;
  // showAllFacilities flag controls whether to display the full list or a short preview

  // Filters
  String _type = 'all';
  bool _openNow = false;
  String? _hospitalTypeFilter;
  String? _pharmacyTypeFilter;
  String? _hospitalOwnershipFilter;
  String? _pharmacyOwnershipFilter;
  String _ownershipFilter = 'any';
  int? _radiusMeters;
  bool _showAllFacilities = false;
  final Set<String> _serviceFilters = <String>{};

  // Ads / highlights
  List<Map<String, String>> _adsList = [];
  List<Map<String, String>> get _ads =>
      _adsList.isNotEmpty ? _adsList : _generateAds();

  late final PageController _adController;
  Timer? _adTimer;

  // Tips + auth
  final AuthService _auth = AuthService.instance;
  int _chatUnreadCount = 0;
  String _tipCategory = 'general';
  List<Map<String, String>> _tips = [];

  void _showAdDetail(Map<String, String> ad) {
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(children: [
          ListTile(
            title: Text(ad['title'] ?? ''),
            subtitle: (ad['subtitle'] ?? '').isNotEmpty
                ? Text(ad['subtitle']!)
                : null,
          ),
          if ((ad['body'] ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(ad['body'] ?? ''),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _adController = PageController(viewportFraction: 0.9);
    _init();
    _search.addListener(_apply);
    _startAdAutoScroll();
  }

  @override
  void dispose() {
    _adTimer?.cancel();
    _adController.dispose();
    _search.removeListener(_apply);
    _search.dispose();
    super.dispose();
  }

  // --- Ads / Highlights ---
  Future<void> _fetchAds() async {
    final bases = ['https://backend-6tzt.onrender.com'];
    for (final b in bases) {
      try {
        var uri = Uri.parse('$b/api/ads');
        if (_currentLocation != null) {
          uri = uri.replace(queryParameters: {
            'lat': _currentLocation!.latitude.toString(),
            'lng': _currentLocation!.longitude.toString()
          });
        }
        final r = await http.get(uri).timeout(const Duration(seconds: 6));
        if (r.statusCode == 200) {
          final data = jsonDecode(r.body) as List<dynamic>;
          final list = data.map((e) {
            try {
              final m = Map<String, dynamic>.from(e as Map);
              return {
                'title': (m['title'] ?? '').toString(),
                'subtitle': (m['subtitle'] ?? '').toString(),
                'image': (m['image'] ?? '').toString()
              };
            } catch (_) {
              return {'title': '', 'subtitle': '', 'image': ''};
            }
          }).toList();
          if (!mounted) return;
          setState(() {
            _adsList = list.cast<Map<String, String>>();
            _startAdAutoScroll();
          });
          return;
        }
      } catch (_) {}
    }
  }

  List<Map<String, String>> _generateAds() {
    final out = <Map<String, String>>[];
    // Popular searches (simple frequency over services)
    final freq = <String, int>{};
    for (final facility in _all) {
      void addSvc(Object? v) {
        if (v == null) return;
        if (v is String) {
          freq[v.toLowerCase()] = (freq[v.toLowerCase()] ?? 0) + 1;
        }
        if (v is List)
          for (final e in v) {
            freq[e.toString().toLowerCase()] =
                (freq[e.toString().toLowerCase()] ?? 0) + 1;
          }
        if (v is Map)
          for (final e in v.values) {
            freq[e.toString().toLowerCase()] =
                (freq[e.toString().toLowerCase()] ?? 0) + 1;
          }
      }
      addSvc(facility['services']);
      addSvc(facility['rating']);
    }
    int count = 0;
    double total = 0.0;
    for (final f in _all) {
      final r = f['rating'];
      if (r is num) {
        total += r.toDouble();
        count += 1;
      }
    }
    final avg = count > 0 ? (total / count) : 0.0;
    out.add({
      'title': 'Community rating',
      'subtitle': count > 0
          ? 'Average ${avg.toStringAsFixed(1)} ★ from $count reviews'
          : 'No ratings yet',
      'image': ''
    });

    // Nearby / top rated
    Map<String, dynamic>? topRated;
    double bestRating = -1.0;
    for (final f in _all) {
      final r = f['rating'];
      if (r is num) {
        final d = r.toDouble();
        if (d > bestRating) {
          bestRating = d;
          topRated = f;
        }
      }
    }
    out.add({
      'title': 'Top rated',
      'subtitle': topRated != null
          ? '${topRated['name'] ?? '-'} • ${bestRating.toStringAsFixed(1)} ★'
          : 'No rated facilities',
      'image': ''
    });

    if (_currentLocation != null && _all.isNotEmpty) {
      Map<String, dynamic>? nearest;
      double nearestD = double.infinity;
      for (final f in _all) {
        final dval = (f['distanceKm'] as double?) ?? double.infinity;
        if (dval < nearestD) {
          nearestD = dval;
          nearest = f;
        }
      }
      if (nearest != null && nearestD.isFinite) {
        out.add({
          'title': 'Nearby',
          'subtitle':
              '${nearest['name'] ?? '-'} • ${nearestD.toStringAsFixed(2)} km',
          'image': ''
        });
      }
    }

    if (out.isEmpty) {
      out.add({'title': 'Highlights', 'subtitle': 'No data', 'image': ''});
    }
    return out;
  }

  void _startAdAutoScroll() {
    _adTimer?.cancel();
    if (_ads.isEmpty) return;
    _adTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!_adController.hasClients) return;
      final currentPage =
          (_adController.page ?? _adController.initialPage).round();
      final next = (currentPage + 1) % _ads.length;
      _adController.animateToPage(next,
          duration: const Duration(milliseconds: 400), curve: Curves.easeInOut);
    });
  }

  Future<void> _init() async {
    await _ensureLoc();
    if (_currentLocation == null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _promptEnableLocation());
    }
    await _load();
    await _fetchAds();
    await _loadTips();
  }

  Future<void> _loadTips() async {
    try {
      await _auth.init();
      final user = _auth.user;
      final cond = (user?['medicalConditions']);
      final conditions = cond is List ? cond.cast<String>() : [];
      if (conditions.isNotEmpty) {
        final lc = conditions.map((e) => e.toLowerCase()).join(' ');
        if (lc.contains('diabetes')) {
          _tipCategory = 'diabetes';
        } else if (lc.contains('hypertension') || lc.contains('blood pressure'))
          _tipCategory = 'hypertension';
        else if (lc.contains('asthma'))
          _tipCategory = 'asthma';
        else
          _tipCategory = 'general';
      } else {
        _tipCategory = 'general';
      }
    } catch (_) {
      _tipCategory = 'general';
    }
    _tips = _getTipsForCategory(_tipCategory);
    // ensure a current tip is selected
    _selectedTip ??= _tips.isNotEmpty ? _tips.first : null;
    if (mounted) setState(() {});
  }

  List<Map<String, String>> _getTipsForCategory(String cat) {
    final general = [
      {
        'title': 'Hand hygiene',
        'body': 'Wash your hands frequently with soap for at least 20 seconds.'
      },
      {
        'title': 'Stay hydrated',
        'body': 'Drink enough water throughout the day to stay hydrated.'
      },
      {
        'title': 'Sleep well',
        'body': 'Aim for 7–8 hours of sleep to support your immune system.'
      }
    ];
    final diabetes = [
      {
        'title': 'Monitor blood sugar',
        'body': 'Check your blood glucose regularly and follow your care plan.'
      },
      {
        'title': 'Healthy carbs',
        'body':
            'Choose whole grains and monitor portion sizes for balanced blood sugar.'
      }
    ];
    final hypertension = [
      {
        'title': 'Reduce salt',
        'body': 'Limit salt intake to help manage blood pressure.'
      },
      {
        'title': 'Stay active',
        'body': 'Aim for regular physical activity like brisk walking.'
      }
    ];
    final asthma = [
      {
        'title': 'Avoid triggers',
        'body': 'Identify and avoid triggers such as smoke and pollen.'
      },
      {
        'title': 'Inhaler technique',
        'body': 'Ensure you use your inhaler correctly; consult your clinician.'
      }
    ];

    switch (cat) {
      case 'diabetes':
        return diabetes + general;
      case 'hypertension':
        return hypertension + general;
      case 'asthma':
        return asthma + general;
      default:
        return general;
    }
  }

  Map<String, String>? _currentTip() {
    return _selectedTip;
  }

  void _showTipDetails(Map<String, String> tip) {
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(children: [
          ListTile(
            title: Text(tip['title'] ?? ''),
            subtitle:
                (tip['body'] ?? '').isNotEmpty ? Text(tip['body']!) : null,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Close'),
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _ensureLoc() async {
    try {
      final status = await Geolocator.checkPermission();
      if (status == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final p = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      _currentLocation = LatLng(p.latitude, p.longitude);
    } catch (_) {
      _currentLocation = null;
    }
  }

  Future<void> _saveChatCache(
      String uid, List<Map<String, dynamic>> msgs) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'chat_cache_$uid';
      final list = msgs.map((m) => jsonEncode(m)).toList();
      await prefs.setStringList(key, list);
    } catch (_) {}
  }

  // Remove messages older than 24 hours except assistant/bot/system messages.
  List<Map<String, dynamic>> _pruneOldMessages(
      List<Map<String, dynamic>> msgs) {
    try {
      final cutoff = DateTime.now().toUtc().subtract(const Duration(days: 1));
      final out = <Map<String, dynamic>>[];
      for (final m in msgs) {
        try {
          final created = m['createdAt']?.toString();

          // Determine if message is from assistant/bot by checking multiple possible fields
          bool isAssistant = false;
          try {
            final fromRaw = m['from'];
            if (fromRaw != null) {
              final from = fromRaw.toString().toLowerCase();
              if (from.contains('bot') ||
                  from.contains('assistant') ||
                  from.contains('system')) {
                isAssistant = true;
              }
            }
          } catch (_) {}
          try {
            final role = m['role']?.toString().toLowerCase();
            if (role == 'assistant' || role == 'bot' || role == 'system') {
              isAssistant = true;
            }
          } catch (_) {}
          try {
            final type = m['type']?.toString().toLowerCase();
            if (type == 'assistant' || type == 'bot' || type == 'system') {
              isAssistant = true;
            }
          } catch (_) {}
          try {
            final senderType = m['senderType']?.toString().toLowerCase();
            if (senderType == 'assistant' ||
                senderType == 'bot' ||
                senderType == 'system') {
              isAssistant = true;
            }
          } catch (_) {}
          try {
            if (m['isAssistant'] == true) isAssistant = true;
          } catch (_) {}
          try {
            final meta = m['meta'];
            if (meta is Map) {
              final metaRole = meta['role']?.toString().toLowerCase();
              if (metaRole == 'assistant' ||
                  metaRole == 'bot' ||
                  metaRole == 'system') {
                isAssistant = true;
              }
              if (meta['isAssistant'] == true) isAssistant = true;
            }
          } catch (_) {}

          if (created == null) {
            out.add(m);
            continue;
          }
          final dt = DateTime.parse(created).toUtc();
          if (isAssistant || dt.isAfter(cutoff)) {
            out.add(m);
          }
        } catch (_) {
          out.add(m);
        }
      }
      return out;
    } catch (_) {
      return msgs;
    }
  }

  Future<List<Map<String, dynamic>>> _loadChatCache(String uid) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'chat_cache_$uid';
      final list = prefs.getStringList(key) ?? [];
      final out = <Map<String, dynamic>>[];
      for (final s in list) {
        try {
          final m = jsonDecode(s) as Map<String, dynamic>;
          out.add(m);
        } catch (_) {}
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  Future<void> _promptEnableLocation() async {
    if (!mounted) return;
    await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
              title: const Text('Location disabled'),
              content: const Text(
                  'Location services appear to be off or unavailable. Enable location to see nearby facilities.'),
              actions: [
                TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Dismiss')),
                TextButton(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await Geolocator.openLocationSettings();
                    },
                    child: const Text('Open Settings')),
                TextButton(
                    onPressed: () async {
                      Navigator.of(ctx).pop();
                      await _ensureLoc();
                      if (_currentLocation != null) {
                        await _load();
                      } else if (mounted)
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted) _promptEnableLocation();
                        });
                    },
                    child: const Text('Retry'))
              ],
            ));
  }

  Future<void> _refreshLocation() async {
    setState(() => _loading = true);
    await _ensureLoc();
    await _load();
  }

  void _showLocationInfo() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Location Info'),
        content: Text(
          _currentLocation != null
              ? 'Latitude: ${_currentLocation!.latitude.toStringAsFixed(6)}\nLongitude: ${_currentLocation!.longitude.toStringAsFixed(6)}'
              : 'Location not available',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _openSearch() {
    final TextEditingController ctl = TextEditingController(text: _search.text);
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => Padding(
              padding:
                  EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                  padding: const EdgeInsets.all(12),
                  child: Row(children: [
                    Expanded(
                        child: TextField(
                            controller: ctl,
                            autofocus: true,
                            decoration:
                                const InputDecoration(hintText: 'Search...'),
                            onSubmitted: (_) {
                              _search.text = ctl.text;
                              _apply();
                              Navigator.of(ctx).pop();
                            })),
                    IconButton(
                        onPressed: () {
                          _search.text = ctl.text;
                          _apply();
                          Navigator.of(ctx).pop();
                        },
                        icon: const Icon(Icons.search))
                  ])),
            ));
  }

  void _openFilters() {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) {
          String localType = _type;
          bool localOpen = _openNow;
          int? localRadius = _radiusMeters;
          String localOwnership = _ownershipFilter;
          final Set<String> localServices = Set.from(_serviceFilters);
          return Padding(
              padding:
                  EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: StatefulBuilder(builder: (context, setSt) {
                return SafeArea(
                    child: Container(
                        padding: const EdgeInsets.all(16),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Row(children: [
                            const Text('Filters',
                                style: TextStyle(
                                    fontSize: 18, fontWeight: FontWeight.bold)),
                            const Spacer(),
                            TextButton(
                                onPressed: () {
                                  setState(() {
                                    _type = 'all';
                                    _hospitalTypeFilter = null;
                                    _pharmacyTypeFilter = null;
                                    _hospitalOwnershipFilter = null;
                                    _pharmacyOwnershipFilter = null;
                                    _openNow = false;
                                    _radiusMeters = null;
                                    _serviceFilters.clear();
                                    _ownershipFilter = 'any';
                                    _apply();
                                  });
                                  Navigator.of(context).pop();
                                },
                                child: const Text('Clear'))
                          ]),
                          const SizedBox(height: 8),
                          Row(children: [
                            const Text('Facility type:'),
                            const SizedBox(width: 8),
                            DropdownButton<String>(
                                value: localType,
                                items: const [
                                  DropdownMenuItem(
                                      value: 'all', child: Text('All')),
                                  DropdownMenuItem(
                                      value: 'hospital',
                                      child: Text('Hospital')),
                                  DropdownMenuItem(
                                      value: 'pharmacy',
                                      child: Text('Pharmacy')),
                                ],
                                onChanged: (v) =>
                                    setSt(() => localType = v ?? 'all'))
                          ]),
                          SwitchListTile(
                              title: const Text('Open now'),
                              value: localOpen,
                              onChanged: (v) => setSt(() => localOpen = v)),
                          const SizedBox(height: 8),
                          Row(children: [
                            const Text('Distance:'),
                            const SizedBox(width: 8),
                            ChoiceChip(
                                label: const Text('Any'),
                                selected: localRadius == null,
                                onSelected: (_) =>
                                    setSt(() => localRadius = null)),
                            const SizedBox(width: 6),
                            ChoiceChip(
                                label: const Text('100 m'),
                                selected: localRadius == 100,
                                onSelected: (_) =>
                                    setSt(() => localRadius = 100)),
                            const SizedBox(width: 6),
                            ChoiceChip(
                                label: const Text('500 m'),
                                selected: localRadius == 500,
                                onSelected: (_) =>
                                    setSt(() => localRadius = 500)),
                            const SizedBox(width: 6),
                            ChoiceChip(
                                label: const Text('1000 m'),
                                selected: localRadius == 1000,
                                onSelected: (_) =>
                                    setSt(() => localRadius = 1000)),
                          ]),
                          const SizedBox(height: 12),
                          Align(
                              alignment: Alignment.centerLeft,
                              child: const Text('Services')),
                          const SizedBox(height: 6),
                          Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: _servicesForType(localType).map((s) {
                                final selected = localServices.contains(s);
                                return FilterChip(
                                    label: Text(s),
                                    selected: selected,
                                    onSelected: (v) => setSt(() {
                                          if (v) {
                                            localServices.add(s);
                                          } else {
                                            localServices.remove(s);
                                          }
                                        }));
                              }).toList()),
                          const SizedBox(height: 12),
                          Row(children: [
                            const Text('Ownership:'),
                            const SizedBox(width: 8),
                            DropdownButton<String>(
                                value: localOwnership,
                                items: const [
                                  DropdownMenuItem(
                                      value: 'any', child: Text('Any')),
                                  DropdownMenuItem(
                                      value: 'public', child: Text('Public')),
                                  DropdownMenuItem(
                                      value: 'private', child: Text('Private')),
                                ],
                                onChanged: (v) =>
                                    setSt(() => localOwnership = v ?? 'any'))
                          ]),
                          const SizedBox(height: 12),
                          Row(children: [
                            Expanded(
                                child: ElevatedButton(
                                    onPressed: () {
                                      setState(() {
                                        _type = localType;
                                        _openNow = localOpen;
                                        _radiusMeters = localRadius;
                                        _ownershipFilter = localOwnership;
                                        _serviceFilters
                                          ..clear()
                                          ..addAll(localServices);
                                        _apply();
                                      });
                                      Navigator.of(context).pop();
                                    },
                                    child: const Text('Apply'))),
                            const SizedBox(width: 12),
                            Expanded(
                                child: OutlinedButton(
                                    onPressed: () {
                                      setSt(() {
                                        localType = 'all';
                                        localOpen = false;
                                        localRadius = null;
                                        localOwnership = 'any';
                                        localServices.clear();
                                      });
                                    },
                                    child: const Text('Reset')))
                          ])
                        ])));
              }));
        });
  }

  List<String> _servicesForType(String type) {
    if (type == 'hospital') {
      return [
        'emergency',
        'maternity',
        'surgery',
        'laboratory',
        'imaging',
        'outpatient'
      ];
    }
    if (type == 'pharmacy') {
      return ['pharmacy', 'delivery', 'online', 'vaccination', 'compounding'];
    }
    final all = <String>{}
      ..addAll([
        'emergency',
        'maternity',
        'surgery',
        'laboratory',
        'imaging',
        'outpatient'
      ])
      ..addAll(
          ['pharmacy', 'delivery', 'online', 'vaccination', 'compounding']);
    return all.toList();
  }

  Widget _iconFilter(
      {required IconData icon,
      required String tooltip,
      required VoidCallback onTap,
      required bool active}) {
    return GestureDetector(
        onTap: onTap,
        child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
                color: active
                    ? Theme.of(context).colorScheme.primary.withOpacity(0.12)
                    : Colors.transparent,
                shape: BoxShape.circle),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon,
                  color: active ? Theme.of(context).colorScheme.primary : null),
              const SizedBox(height: 4),
              SizedBox(
                  width: 56,
                  child: Text(tooltip,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 10)))
            ])));
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final bases = ['https://backend-6tzt.onrender.com'];
    for (final b in bases) {
      try {
        final uri = Uri.parse('$b/api/facilities');
        final r = await http.get(uri).timeout(const Duration(seconds: 6));
        if (r.statusCode == 200) {
          final data = jsonDecode(r.body) as List<dynamic>;
          final list =
              data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          if (_currentLocation != null) {
            for (final f in list) {
              final loc = f['location'];
              if (loc is Map &&
                  loc['coordinates'] is List &&
                  (loc['coordinates'] as List).length >= 2) {
                final c = List.from(loc['coordinates']);
                final lng = (c[0] as num).toDouble();
                final lat = (c[1] as num).toDouble();
                f['distanceKm'] = _distanceKm(_currentLocation!.latitude,
                    _currentLocation!.longitude, lat, lng);
              } else {
                f['distanceKm'] = double.infinity;
              }
            }
          } else {
            for (final f in list) {
              f['distanceKm'] = double.infinity;
            }
          }
          _all = list.cast<Map<String, dynamic>>();
          _apply();
          return;
        }
      } catch (_) {}
    }
    setState(() {
      _all = [];
      _filtered = [];
      _loading = false;
    });
  }

  double _deg2rad(double deg) => deg * (pi / 180.0);
  double _distanceKm(double lat1, double lon1, double lat2, double lon2) {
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

  bool _isOpen(Map<String, dynamic> f) {
    if (f.containsKey('isOpen')) return f['isOpen'] == true;
    final oh = (f['openingHours'] ?? '').toString().toLowerCase();
    return oh.contains('24') || oh.contains('24/7') || (f['is24Hours'] == true);
  }

  void _apply() {
    final q = _search.text.trim().toLowerCase();
    var list = _all.where((f) {
      if (_type != 'all') {
        final t = (f['type'] ?? '').toString().toLowerCase();
        if (t != _type) return false;
      }
      if (_ownershipFilter != 'any') {
        final own = (f['ownership'] ?? f['ownershipType'] ?? '')
            .toString()
            .toLowerCase();
        if (own.isEmpty) return false;
        if (own != _ownershipFilter) return false;
      }
      if (_serviceFilters.isNotEmpty) {
        final services = <String>[];
        void addSvc(Object? v) {
          if (v == null) return;
          if (v is String) {
            services.add(v.toLowerCase());
          } else if (v is List)
            services.addAll(v.map((e) => e.toString().toLowerCase()));
          else if (v is Map)
            services.addAll(v.values.map((e) => e.toString().toLowerCase()));
        }

        addSvc(f['services']);
        addSvc(f['service']);
        addSvc(f['categories']);
        if (!_serviceFilters
            .any((sel) => services.any((s) => s.contains(sel)))) {
          return false;
        }
      }
      if (_type == 'hospital' &&
          _hospitalTypeFilter != null &&
          _hospitalTypeFilter != 'any') {
        final want = _hospitalTypeFilter!.toLowerCase();
        final keyVals = <String>[];
        void addIf(Object? v) {
          if (v == null) return;
          if (v is String) keyVals.add(v.toLowerCase());
          if (v is List) {
            keyVals.addAll(v.map((e) => e.toString().toLowerCase()));
          }
          if (v is Map) {
            keyVals.addAll(v.values.map((e) => e.toString().toLowerCase()));
          }
        }

        addIf(f['hospitalType']);
        addIf(f['subtype']);
        addIf(f['category']);
        addIf(f['typeDetail']);
        addIf(f['kind']);
        addIf(f['services']);
        addIf(f['name']);
        if (!keyVals.any((kv) => kv.contains(want))) return false;
      }
      if (_openNow && !_isOpen(f)) return false;
      if (q.isNotEmpty) {
        final parts = <String>[];
        void addField(Object? v) {
          if (v == null) return;
          if (v is String) {
            parts.add(v.toLowerCase());
          } else if (v is List)
            parts.addAll(v.map((e) => e.toString().toLowerCase()));
          else if (v is Map)
            parts.addAll(v.values.map((e) => e.toString().toLowerCase()));
          else
            parts.add(v.toString().toLowerCase());
        }

        addField(f['name']);
        addField(f['type']);
        addField(f['hospitalType']);
        addField(f['pharmacyType']);
        addField(f['subtype']);
        addField(f['category']);
        addField(f['typeDetail']);
        addField(f['kind']);
        addField(f['services']);
        addField(f['address']);
        addField(f['ownership']);
        addField(f['phone']);
        addField(f['contact']);
        addField(f['email']);
        addField(f['_id']);
        final hay = parts.join(' ');
        final qDigits = q.replaceAll(RegExp(r'[^0-9]'), '');
        bool phoneMatch = false;
        if (qDigits.isNotEmpty) {
          final phones = <String>[];
          void collectPhones(Object? v) {
            if (v == null) return;
            if (v is String) {
              phones.add(v);
            } else if (v is List) phones.addAll(v.map((e) => e.toString()));
          }

          collectPhones(f['phone']);
          collectPhones(f['contact']);
          for (final p in phones) {
            final pd = p.replaceAll(RegExp(r'[^0-9]'), '');
            if (pd.contains(qDigits)) {
              phoneMatch = true;
              break;
            }
          }
        }
        if (!(hay.contains(q) || phoneMatch)) return false;
      }
      return true;
    }).toList();

    if (_currentLocation != null && _radiusMeters != null) {
      final maxKm = _radiusMeters! / 1000.0;
      list = list
          .where(
              (f) => ((f['distanceKm'] as double?) ?? double.infinity) <= maxKm)
          .toList();
    }
    list.sort((a, b) => ((a['distanceKm'] as double?) ?? double.infinity)
        .compareTo(((b['distanceKm'] as double?) ?? double.infinity)));
    setState(() {
      _filtered = list;
      _loading = false;
      _showAllFacilities = false;
    });
  }

  void _openDirections(Map<String, dynamic> f) {
    _openDirectionsAsync(f);
  }

  Future<bool> _hasInternet() async {
    try {
      final conn = await Connectivity().checkConnectivity();
      if (conn == ConnectivityResult.none) return false;
    } catch (_) {}
    try {
      final uri = Uri.parse('${Api.baseUrl}/facilities');
      final resp = await http.get(uri).timeout(const Duration(seconds: 4));
      return resp.statusCode >= 200 && resp.statusCode < 500;
    } catch (_) {}
    try {
      final resp = await http
          .get(Uri.parse('https://www.google.com/generate_204'))
          .timeout(const Duration(seconds: 4));
      return resp.statusCode == 204 || resp.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  Future<void> _openDirectionsAsync(Map<String, dynamic> f) async {
    final loc = f['location'];
    if (loc is! Map ||
        loc['coordinates'] is! List ||
        (loc['coordinates'] as List).length < 2) {
      return;
    }
    final coords = loc['coordinates'] as List;
    final lat = coords[1];
    final lng = coords[0];
    final haveInternet = await _hasInternet();
    if (!haveInternet) {
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: const Text('No internet connection'),
                  content: const Text(
                      'Internet appears to be offline. You can open the map (may show cached tiles) or copy coordinates.'),
                  actions: [
                    TextButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                        },
                        child: const Text('Cancel')),
                    TextButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          if (_currentLocation != null) {
                            MapNav.instance.open(_currentLocation!,
                                LatLng(lat as double, lng as double));
                          } else {
                            MapNav.instance.open(LatLng(0, 0),
                                LatLng(lat as double, lng as double));
                          }
                        },
                        child: const Text('Open map')),
                    TextButton(
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          await Clipboard.setData(ClipboardData(
                              text: '${lat.toString()},${lng.toString()}'));
                        },
                        child: const Text('Copy coords'))
                  ]));
      return;
    }
    if (_currentLocation != null) {
      MapNav.instance
          .open(_currentLocation!, LatLng(lat as double, lng as double));
    } else {
      await launchUrlString(
          'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng');
    }
  }

  void _callNumber(String? n) {
    if (n == null || n.isEmpty) return;
    launchUrlString('tel:$n');
  }

  void _showDetail(Map<String, dynamic> f) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final phone = (f['phone'] ?? f['contact'] ?? '') as String? ?? '';
        final services = (f['services'] is List)
            ? (f['services'] as List)
                .map((it) {
                  if (it is String) return it;
                  if (it is Map) {
                    return (it['name'] ?? it['label'] ?? it.toString());
                  }
                  return it.toString();
                })
                .toList()
                .join(', ')
            : (f['services'] ?? '');
        final hours = f['openingHours'] ?? f['hours'] ?? 'N/A';

        return DraggableScrollableSheet(
          initialChildSize: 0.36,
          minChildSize: 0.2,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: Theme.of(context).canvasColor,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
              ),
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                controller: scrollController,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(top: 12, bottom: 8),
                        decoration: BoxDecoration(
                          color: Colors.grey[400],
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    Text(
                      f['name'] ?? 'Facility',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text('ID: ${f['_id'] ?? f['id'] ?? '-'}'),
                    const SizedBox(height: 6),
                    Text('Type: ${f['type'] ?? 'N/A'}'),
                    const SizedBox(height: 6),
                    Text('Address: ${f['address'] ?? '-'}'),
                    const SizedBox(height: 6),
                    Text('Phone: $phone'),
                    const SizedBox(height: 6),
                    Text('Hours: $hours'),
                    const SizedBox(height: 6),
                    Text('Services: $services'),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _callNumber(phone),
                          icon: const Icon(Icons.call),
                          label: const Text('Call'),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: () => _openDirections(f),
                          icon: const Icon(Icons.directions),
                          label: const Text('Directions'),
                        ),
                        const Spacer(),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openChatBot() {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => FutureBuilder<void>(
            future: _loadChatAndShow(),
            builder: (context, snap) => const SizedBox.shrink()));
  }

  Future<void> _loadChatAndShow() async {
    await _auth.init();
    final uid = _auth.user?['id'] ?? _auth.user?['_id'];
    List<Map<String, dynamic>> serverMsgs = [];
    if (uid != null) {
      final bases = ['https://backend-6tzt.onrender.com'];
      for (final b in bases) {
        try {
          final uri = Uri.parse('$b/api/chat/messages')
              .replace(queryParameters: {'userId': uid.toString()});
          final headers = <String, String>{};
          if (_auth.token != null) {
            headers['Authorization'] = 'Bearer ${_auth.token}';
          }
          final r = await http
              .get(uri, headers: headers)
              .timeout(const Duration(seconds: 6));
          if (r.statusCode == 200) {
            final data = jsonDecode(r.body) as List<dynamic>;
            serverMsgs =
                data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
            break;
          }
        } catch (_) {}
      }
    }
    // compute unread count from server messages (not yet read and not from self)
    try {
      final uidStr = uid?.toString() ?? 'anonymous';
      int unread = 0;
      for (final m in serverMsgs) {
        try {
          final from = m['from']?.toString() ?? '';
          final isAssistant = from.toLowerCase() == 'bot' ||
              from.toLowerCase() == 'system' ||
              from.toLowerCase() == 'assistant';
          if (!isAssistant &&
              uid != null &&
              from != uidStr &&
              m['read'] != true) {
            unread++;
          }
        } catch (_) {}
      }
      setState(() => _chatUnreadCount = unread);
    } catch (_) {}
    // always attempt to load cached messages and merge with server results
    try {
      final uidStr = uid?.toString() ?? 'anonymous';
      final cached = await _loadChatCache(uidStr);
      if (cached.isNotEmpty) {
        final merged = <Map<String, dynamic>>[];
        final seen = <String>{};
        // prefer server messages
        for (final m in serverMsgs) {
          final k = (m['_id']?.toString()) ??
              (m['createdAt']?.toString()) ??
              jsonEncode(m);
          if (!seen.contains(k)) {
            merged.add(m);
            seen.add(k);
          }
        }
        // append cached messages that server didn't return
        for (final m in cached) {
          final k = (m['_id']?.toString()) ??
              (m['createdAt']?.toString()) ??
              jsonEncode(m);
          if (!seen.contains(k)) {
            merged.add(m);
            seen.add(k);
          }
        }
        serverMsgs = merged;
        try {
          await _saveChatCache(uidStr, serverMsgs);
        } catch (_) {}
      } else if (serverMsgs.isEmpty) {
        // no server data and no cache
        serverMsgs = [];
      }
    } catch (_) {}

    // mark server msgs as read locally when opening later
    if (uid != null) {
      try {
        for (final m in serverMsgs) {
          final from = m['from']?.toString() ?? '';
          if (from != uid.toString()) m['read'] = true;
        }
        final uidStr = uid?.toString() ?? 'anonymous';
        try {
          await _saveChatCache(uidStr, serverMsgs);
        } catch (_) {}
      } catch (_) {}
    }

    if (!mounted) return;

    // clear unread counter when opening chat
    try {
      setState(() => _chatUnreadCount = 0);
    } catch (_) {}

    IO.Socket? socket;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final msgs = <Map<String, dynamic>>[];
        // determine conversationId from server messages if present
        String? conversationId;
        if (serverMsgs.isNotEmpty) {
          msgs.addAll(serverMsgs);
          try {
            // prefer explicit conversationId on messages
            conversationId = serverMsgs
                .firstWhere((m) => m['conversationId'] != null,
                    orElse: () => serverMsgs.first)['conversationId']
                ?.toString();
          } catch (_) {
            conversationId = serverMsgs.first['conversationId']?.toString() ??
                serverMsgs.first['_id']?.toString();
          }
          try {
            msgs.sort((a, b) {
              final ta = a['createdAt']?.toString() ?? '';
              final tb = b['createdAt']?.toString() ?? '';
              try {
                final da = DateTime.parse(ta);
                final db = DateTime.parse(tb);
                return da.compareTo(db);
              } catch (_) {
                return ta.compareTo(tb);
              }
            });
          } catch (_) {}
        }
        final TextEditingController ctl = TextEditingController();

        return StatefulBuilder(builder: (context, setSt) {
          ScrollController? chatScrollController;
          if (socket == null) {
            try {
              final url = 'https://backend-6tzt.onrender.com';
              socket = IO.io(url, <String, dynamic>{
                'transports': ['websocket'],
                'autoConnect': false,
                'query': {'userId': uid?.toString() ?? 'anonymous'}
              });
              socket!.connect();

              // connected
              socket!.on('connect', (_) {
                socket!.emit('register', {'userId': uid});
                print('CHAT_DEBUG: socket connected, uid=${uid?.toString()}');
                print(
                    'CHAT_DEBUG: register emitted for uid=${uid?.toString()}');
              });
              socket!.on('connect_error', (err) {
                print('CHAT_DEBUG: connect_error: $err');
              });
              socket!.on('error', (err) {
                print('CHAT_DEBUG: socket_error: $err');
              });
              socket!.on('disconnect', (reason) {
                print('CHAT_DEBUG: socket_disconnect: $reason');
              });

              // chat message handler
              socket!.on('chat_message', (data) {
                try {
                  Map<String, dynamic> m;
                  if (data is Map) {
                    m = Map<String, dynamic>.from(data);
                  } else {
                    m = jsonDecode(data.toString()) as Map<String, dynamic>;
                  }

                  // normalize shape
                  try {
                    if (m.containsKey('message') && m['message'] is Map) {
                      m = Map<String, dynamic>.from(m['message'] as Map);
                    }
                    if ((m['text'] == null || m['text'].toString().isEmpty)) {
                      final alt = m['body'] ??
                          m['msg'] ??
                          m['messageText'] ??
                          m['content'];
                      if (alt != null) m['text'] = alt.toString();
                    }
                    if (m['from'] == null || m['from'].toString().isEmpty) {
                      final altFrom = m['sender'] ??
                          m['senderId'] ??
                          (m['meta'] is Map
                              ? (m['meta']['senderId'] ?? m['meta']['userId'])
                              : null);
                      if (altFrom != null) m['from'] = altFrom.toString();
                    }
                    if (m['_id'] == null && m['id'] != null) m['_id'] = m['id'];
                    if (m['createdAt'] == null) {
                      m['createdAt'] = DateTime.now().toIso8601String();
                    }
                  } catch (_) {}

                  // DEBUG: bypass to accept all incoming messages
                  const bool debugAcceptAll = true;
                  if (debugAcceptAll) {
                    setSt(() {
                      final idx = msgs.indexWhere((x) {
                        try {
                          if (x['_id'] != null && m['_id'] != null) {
                            return x['_id'] == m['_id'];
                          }
                          return (x['createdAt']?.toString() ?? '') ==
                              (m['createdAt']?.toString() ?? '');
                        } catch (_) {
                          return false;
                        }
                      });
                      if (idx != -1) {
                        msgs[idx] = Map<String, dynamic>.from(m);
                      } else {
                        msgs.add(Map<String, dynamic>.from(m));
                      }
                      try {
                        msgs.sort((a, b) {
                          final ta = a['createdAt']?.toString() ?? '';
                          final tb = b['createdAt']?.toString() ?? '';
                          try {
                            final da = DateTime.parse(ta);
                            final db = DateTime.parse(tb);
                            return da.compareTo(db);
                          } catch (_) {
                            return ta.compareTo(tb);
                          }
                        });
                      } catch (_) {}
                      try {
                        final uidStr = uid?.toString() ?? 'anonymous';
                        _saveChatCache(uidStr, msgs);
                      } catch (_) {}
                      try {
                        if (chatScrollController?.hasClients == true) {
                          chatScrollController!.animateTo(
                              chatScrollController!.position.maxScrollExtent,
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOut);
                        }
                      } catch (_) {}
                    });
                    return;
                  }

                  // ignore messages not part of this conversation or not intended for this user
                  print('CHAT_DEBUG: received chat_message => $m');
                  final incomingConv = m['conversationId']?.toString();
                  if (conversationId != null &&
                      incomingConv != null &&
                      incomingConv != conversationId) {
                    return;
                  }
                  if (conversationId == null) {
                    final to = m['to']?.toString();
                    final meta = m['meta'];
                    String? metaUser;
                    try {
                      if (meta is Map) {
                        metaUser = (meta['userId'] ??
                                meta['recipientId'] ??
                                meta['senderId'])
                            ?.toString();
                      }
                      print(
                          'CHAT_DEBUG: msg.to=$to metaUser=$metaUser uid=${uid?.toString()} from=${m['from']?.toString()}');
                    } catch (_) {}
                    if (to != null &&
                        uid != null &&
                        to != uid.toString() &&
                        metaUser != uid?.toString() &&
                        m['from']?.toString() != uid?.toString()) {
                      return;
                    }
                  }

                  // robust dedupe
                  int existingIndex = msgs.indexWhere((x) {
                    try {
                      if (x['_id'] != null && m['_id'] != null) {
                        return x['_id'] == m['_id'];
                      }
                      final xa = x['createdAt']?.toString();
                      final ma = m['createdAt']?.toString();
                      if (xa != null && ma != null && xa == ma) return true;
                      final fromMatch = (x['from']?.toString() ?? '') ==
                          (m['from']?.toString() ?? '');
                      final textMatch = (x['text']?.toString() ?? '') ==
                          (m['text']?.toString() ?? '');
                      if (fromMatch && textMatch && xa != null && ma != null) {
                        final xd = DateTime.tryParse(xa);
                        final md = DateTime.tryParse(ma);
                        if (xd != null && md != null) {
                          return xd.difference(md).inSeconds.abs() <= 5;
                        }
                      }
                    } catch (_) {}
                    return false;
                  });

                  setSt(() {
                    if (existingIndex != -1) {
                      msgs[existingIndex] = m;
                    } else {
                      msgs.add(m);
                    }
                    try {
                      msgs.sort((a, b) {
                        final ta = a['createdAt']?.toString() ?? '';
                        final tb = b['createdAt']?.toString() ?? '';
                        try {
                          final da = DateTime.parse(ta);
                          final db = DateTime.parse(tb);
                          return da.compareTo(db);
                        } catch (_) {
                          return ta.compareTo(tb);
                        }
                      });
                    } catch (_) {}
                    try {
                      if (chatScrollController?.hasClients == true) {
                        chatScrollController!.animateTo(
                            chatScrollController!.position.maxScrollExtent,
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut);
                      }
                    } catch (_) {}
                    try {
                      final uidStr = uid?.toString() ?? 'anonymous';
                      _saveChatCache(uidStr, msgs);
                    } catch (_) {}
                    print(
                        'CHAT_DEBUG: msgs.length=${msgs.length} after insert/update');
                  });
                } catch (e, st) {
                  print('CHAT_ERROR: chat_message handler error: $e\n$st');
                }
              });

              // handle message deletions
              socket!.on('message_deleted', (data) {
                try {
                  // Only remove deleted messages that are NOT from the assistant/bot
                  setSt(() {
                    final delId = (data is Map && data['id'] != null)
                        ? data['id']?.toString()
                        : (data is Map && data['_id'] != null
                            ? data['_id']?.toString()
                            : null);
                    if (delId == null) return;
                    msgs.removeWhere((x) {
                      try {
                        final mid = x['_id']?.toString() ?? '';
                        final from =
                            (x['from']?.toString() ?? '').toLowerCase();
                        final isAssistant = (from == 'bot' ||
                            from == 'assistant' ||
                            from == 'system');
                        if (isAssistant) {
                          return false; // keep assistant messages
                        }
                        return mid == delId;
                      } catch (_) {
                        return false;
                      }
                    });
                  });
                } catch (_) {}
              });

              // handle conversation cleared
              socket!.on('conversation_cleared', (data) {
                try {
                  // When conversation is cleared by admin, preserve assistant/bot messages
                  final convId = (data is Map && data['id'] != null)
                      ? data['id']?.toString()
                      : (data is Map && data['conversationId'] != null
                          ? data['conversationId']?.toString()
                          : null);
                  if (convId == null) return;
                  setSt(() {
                    msgs.removeWhere((x) {
                      try {
                        final cid = (x['conversationId']?.toString() ?? '');
                        if (cid != convId) return false;
                        final from =
                            (x['from']?.toString() ?? '').toLowerCase();
                        final isAssistant = (from == 'bot' ||
                            from == 'assistant' ||
                            from == 'system');
                        return !isAssistant; // remove only non-assistant messages
                      } catch (_) {
                        return false;
                      }
                    });
                  });
                  try {
                    final uidStr = uid?.toString() ?? 'anonymous';
                    _saveChatCache(uidStr, msgs);
                  } catch (_) {}
                } catch (_) {}
              });
            } catch (e, st) {
              print('CHAT_ERROR: socket init error: $e\n$st');
            }
          }

          // ensure the list scrolls to bottom when the sheet renders
          WidgetsBinding.instance.addPostFrameCallback((_) {
            try {
              if (chatScrollController?.hasClients == true) {
                chatScrollController!
                    .jumpTo(chatScrollController!.position.maxScrollExtent);
              }
            } catch (_) {}
          });

          // selection set for this modal (persists within closure)
          final Set<String> selected = <String>{};
          // pending attachments for the compose box
          final List<Map<String, dynamic>> pendingAttachments =
              <Map<String, dynamic>>[];

          // pick a file and upload to server, then add to pendingAttachments
          Future<void> pickAndUploadAttachment() async {
            try {
              final result =
                  await FilePicker.platform.pickFiles(withData: true);
              if (result == null || result.files.isEmpty) return;
              final picked = result.files.first;
              // try both bases
              final bases = ['https://backend-6tzt.onrender.com'];
              Map<String, dynamic>? uploaded;
              for (final b in bases) {
                try {
                  final uri = Uri.parse('$b/api/uploads');
                  final request = http.MultipartRequest('POST', uri);
                  if (_auth.token != null) {
                    request.headers['Authorization'] = 'Bearer ${_auth.token}';
                  }
                  if (picked.bytes != null) {
                    request.files.add(http.MultipartFile.fromBytes(
                        'file', picked.bytes!,
                        filename: picked.name));
                  } else if (picked.path != null) {
                    request.files.add(await http.MultipartFile.fromPath(
                        'file', picked.path!));
                  } else {
                    continue;
                  }
                  final streamed =
                      await request.send().timeout(const Duration(seconds: 10));
                  final resp = await http.Response.fromStream(streamed);
                  if (resp.statusCode >= 200 && resp.statusCode < 300) {
                    try {
                      final j = jsonDecode(resp.body) as Map<String, dynamic>;
                      uploaded = j;
                      break;
                    } catch (_) {}
                  }
                } catch (e) {}
              }
              if (uploaded != null) {
                setSt(() {
                  pendingAttachments.add({
                    'url':
                        uploaded!['url'] ?? uploaded['filename'] ?? picked.name,
                    'filename': uploaded['filename'] ?? picked.name,
                    'type': uploaded['type'] ?? 'file'
                  });
                });
              } else {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Upload failed')));
                }
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Attachment error: $e')));
              }
            }
          }

          // helper: start a new chat (keep assistant/bot messages, clear user/admin)
          Future<void> newChatModal() async {
            setSt(() {
              try {
                msgs.removeWhere((m) {
                  try {
                    final from = (m['from']?.toString() ?? '').toLowerCase();
                    final isAssistant = (from == 'bot' ||
                        from == 'assistant' ||
                        from == 'system');
                    return !isAssistant;
                  } catch (_) {
                    return true;
                  }
                });
                conversationId = null;
                // Insert an admin/system message indicating a new chat started
                final nowIso = DateTime.now().toIso8601String();
                final adminMsg = <String, dynamic>{
                  '_id':
                      'admin_newchat_${DateTime.now().millisecondsSinceEpoch}',
                  'from': 'admin',
                  'text': 'New chat started',
                  'createdAt': nowIso,
                  'meta': {'fullName': 'Admin'}
                };
                msgs.add(adminMsg);
              } catch (_) {}
            });
            try {
              final uidStr = uid?.toString() ?? 'anonymous';
              await _saveChatCache(uidStr, msgs);
            } catch (_) {}
          }

          // helper: copy entire conversation
          Future<void> copyConversationModal() async {
            final buf = StringBuffer();
            for (final item in msgs) {
              try {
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
                buf.writeln(
                    '[$when] ${senderName.isNotEmpty ? senderName : from}:');
                buf.writeln(text);
                buf.writeln('');
              } catch (_) {}
            }
            final txt = buf.toString().trim();
            if (txt.isEmpty) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Nothing to copy')));
              }
              return;
            }
            try {
              await Clipboard.setData(ClipboardData(text: txt));
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Conversation copied')));
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('Copy failed: $e')));
              }
            }
          }

          Future<void> copySelectedModal() async {
            if (selected.isEmpty) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('No messages selected')));
              }
              return;
            }
            final buf = StringBuffer();
            for (final item in msgs) {
              try {
                final m = Map<String, dynamic>.from(item);
                final id =
                    (m['_id'] ?? m['id'] ?? m['createdAt'])?.toString() ?? '';
                if (!selected.contains(id)) continue;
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
                buf.writeln(
                    '[$when] ${senderName.isNotEmpty ? senderName : from}:');
                buf.writeln(text);
                buf.writeln('');
              } catch (_) {}
            }
            final txt = buf.toString().trim();
            if (txt.isEmpty) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Selected messages empty')));
              }
              return;
            }
            try {
              await Clipboard.setData(ClipboardData(text: txt));
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Selected messages copied')));
              }
              setSt(() => selected.clear());
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('Copy failed: $e')));
              }
            }
          }

          // helper: delete selected messages
          Future<void> deleteSelectedModal() async {
            if (selected.isEmpty) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('No messages selected')));
              }
              return;
            }
            // attempt server-side deletion for each selected message
            final ids = <String>[];
            for (final m in msgs) {
              try {
                final id =
                    (m['_id'] ?? m['id'] ?? m['createdAt'])?.toString() ?? '';
                if (selected.contains(id)) ids.add(id);
              } catch (_) {}
            }
            final bases = ['https://backend-6tzt.onrender.com'];
            for (final id in ids) {
              for (final b in bases) {
                try {
                  final uri = Uri.parse('$b/api/chat/messages/$id/delete');
                  final headers = <String, String>{
                    'Content-Type': 'application/json'
                  };
                  if (_auth.token != null) {
                    headers['Authorization'] = 'Bearer ${_auth.token}';
                  }
                  final r = await http
                      .post(uri, headers: headers)
                      .timeout(const Duration(seconds: 6));
                  if (r.statusCode >= 200 && r.statusCode < 300) {
                    break; // success for this id
                  }
                } catch (_) {}
              }
            }

            // remove locally regardless (server may have deleted or not)
            setSt(() {
              msgs.removeWhere((m) {
                try {
                  final id =
                      (m['_id'] ?? m['id'] ?? m['createdAt'])?.toString() ?? '';
                  return selected.contains(id);
                } catch (_) {
                  return false;
                }
              });
              selected.clear();
            });
            try {
              final uidStr = uid?.toString() ?? 'anonymous';
              await _saveChatCache(uidStr, msgs);
            } catch (_) {}
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Messages deleted')));
            }
          }

          // helper: flag selected messages (mark with meta.flagged)
          Future<void> flagSelectedModal() async {
            if (selected.isEmpty) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('No messages selected')));
              }
              return;
            }
            // attempt to flag on server by sending conversation flag with message ids
            final ids = <String>[];
            for (final m in msgs) {
              try {
                final id =
                    (m['_id'] ?? m['id'] ?? m['createdAt'])?.toString() ?? '';
                if (selected.contains(id)) ids.add(id);
              } catch (_) {}
            }
            final bases = ['https://backend-6tzt.onrender.com'];
            bool serverFlagged = false;
            if (conversationId != null && ids.isNotEmpty) {
              final reason = 'flagged messages: ${ids.join(',')}';
              for (final b in bases) {
                try {
                  final uri = Uri.parse(
                      '$b/api/chat/conversation/${conversationId!}/flag');
                  final headers = <String, String>{
                    'Content-Type': 'application/json'
                  };
                  if (_auth.token != null) {
                    headers['Authorization'] = 'Bearer ${_auth.token}';
                  }
                  final body = jsonEncode({'reason': reason});
                  final r = await http
                      .post(uri, headers: headers, body: body)
                      .timeout(const Duration(seconds: 6));
                  if (r.statusCode >= 200 && r.statusCode < 300) {
                    serverFlagged = true;
                    break;
                  }
                } catch (_) {}
              }
            }

            // update local meta.flagged for selected messages
            setSt(() {
              for (var i = 0; i < msgs.length; i++) {
                try {
                  final m = msgs[i];
                  final id =
                      (m['_id'] ?? m['id'] ?? m['createdAt'])?.toString() ?? '';
                  if (selected.contains(id)) {
                    final meta = (m['meta'] is Map)
                        ? Map<String, dynamic>.from(m['meta'])
                        : <String, dynamic>{};
                    meta['flagged'] = true;
                    meta['flaggedBy'] = 'admin';
                    if (serverFlagged) meta['flaggedServer'] = true;
                    m['meta'] = meta;
                    msgs[i] = m;
                  }
                } catch (_) {}
              }
              selected.clear();
            });

            try {
              final uidStr = uid?.toString() ?? 'anonymous';
              await _saveChatCache(uidStr, msgs);
            } catch (_) {}
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Messages flagged')));
            }
          }

          // Move send() to a local variable as an anonymous function
          Future<Null> send() async {
            final txt = ctl.text.trim();
            if (txt.isEmpty) return;
            final fromId = uid ?? 'anonymous';
            final uidStr = uid?.toString() ?? 'anonymous';
            final newMsg = {
              'from': fromId,
              'text': txt,
              'createdAt': DateTime.now().toIso8601String(),
              '_local': true,
              if (conversationId != null) 'conversationId': conversationId,
              if (pendingAttachments.isNotEmpty)
                'attachments': pendingAttachments
            };
            setSt(() => msgs.add(newMsg));
            try {
              if (chatScrollController?.hasClients == true) {
                chatScrollController!.animateTo(
                    chatScrollController!.position.maxScrollExtent,
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeOut);
              }
            } catch (_) {}
            try {
              _saveChatCache(uidStr, msgs);
            } catch (_) {}
            ctl.clear();
            final bases = ['https://backend-6tzt.onrender.com'];
            for (final b in bases) {
              try {
                final uri = Uri.parse('$b/api/chat/messages');
                final headers = {'Content-Type': 'application/json'};
                if (_auth.token != null) {
                  headers['Authorization'] = 'Bearer ${_auth.token}';
                }
                final bodyMap = {'from': fromId, 'text': txt};
                if (conversationId != null) {
                  bodyMap['conversationId'] = conversationId;
                } else if (uid != null)
                  bodyMap['conversationId'] = uid.toString();
                final body = jsonEncode(bodyMap);
                final r = await http
                    .post(uri, headers: headers, body: body)
                    .timeout(const Duration(seconds: 6));
                if (r.statusCode >= 200 && r.statusCode < 300) {
                  try {
                    final mRaw = jsonDecode(r.body);
                    Map<String, dynamic> m = mRaw is Map
                        ? Map<String, dynamic>.from(mRaw)
                        : <String, dynamic>{};
                    try {
                      if (m.containsKey('message') && m['message'] is Map) {
                        m = Map<String, dynamic>.from(m['message'] as Map);
                      }
                      if ((m['text'] == null || m['text'].toString().isEmpty)) {
                        final alt = m['body'] ??
                            m['msg'] ??
                            m['messageText'] ??
                            m['content'];
                        if (alt != null) m['text'] = alt.toString();
                      }
                      if (m['from'] == null || m['from'].toString().isEmpty) {
                        final altFrom = m['sender'] ??
                            m['senderId'] ??
                            (m['meta'] is Map
                                ? (m['meta']['senderId'] ?? m['meta']['userId'])
                                : null);
                        if (altFrom != null) m['from'] = altFrom.toString();
                      }
                      if (m['_id'] == null && m['id'] != null) {
                        m['_id'] = m['id'];
                      }
                      if (m['createdAt'] == null) {
                        m['createdAt'] = DateTime.now().toIso8601String();
                      }
                    } catch (_) {}
                    setSt(() {
                      // update conversationId if server provided one
                      if (conversationId == null &&
                          m['conversationId'] != null) {
                        conversationId = m['conversationId']?.toString();
                      }
                      // find existing optimistic message to replace
                      int existingIndex = msgs.indexWhere((x) {
                        try {
                          if (x['_id'] != null && m['_id'] != null) {
                            return x['_id'] == m['_id'];
                          }
                          final xa = x['createdAt']?.toString();
                          final ma = m['createdAt']?.toString();
                          if (xa != null && ma != null && xa == ma) return true;
                          final fromMatch = (x['from']?.toString() ?? '') ==
                              (m['from']?.toString() ?? '');
                          final textMatch = (x['text']?.toString() ?? '') ==
                              (m['text']?.toString() ?? '');
                          if (fromMatch &&
                              textMatch &&
                              xa != null &&
                              ma != null) {
                            final xd = DateTime.tryParse(xa);
                            final md = DateTime.tryParse(ma);
                            if (xd != null && md != null) {
                              return xd.difference(md).inSeconds.abs() <= 5;
                            }
                          }
                        } catch (_) {}
                        return false;
                      });
                      if (existingIndex != -1) {
                        msgs[existingIndex] = m;
                      } else {
                        msgs.add(m);
                      }
                      try {
                        msgs.sort((a, b) {
                          final ta = a['createdAt']?.toString() ?? '';
                          final tb = b['createdAt']?.toString() ?? '';
                          try {
                            final da = DateTime.parse(ta);
                            final db = DateTime.parse(tb);
                            return da.compareTo(db);
                          } catch (_) {
                            return ta.compareTo(tb);
                          }
                        });
                      } catch (_) {}
                    });
                    try {
                      _saveChatCache(uidStr, msgs);
                    } catch (_) {}
                    // clear pending attachments on successful send
                    setSt(() => pendingAttachments.clear());
                  } catch (_) {}
                  break;
                }
              } catch (e, st) {
                print('CHAT_ERROR: send() http error for base $b: $e\n$st');
              }
            }
          }

          return Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom),
              child: DraggableScrollableSheet(
                  initialChildSize: 0.6,
                  minChildSize: 0.3,
                  maxChildSize: 0.95,
                  expand: false,
                  builder: (context, sc) {
                    chatScrollController = sc;
                    return Container(
                        decoration: BoxDecoration(
                            color: Theme.of(context).canvasColor,
                            borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(16))),
                        child: Column(children: [
                          // Header: profile avatar, title, history and copy actions
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                            child: selected.isNotEmpty
                                ? Row(
                                    children: [
                                      IconButton(
                                          onPressed: () =>
                                              setSt(() => selected.clear()),
                                          icon: const Icon(Icons.close)),
                                      Text('${selected.length} selected',
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w600)),
                                      const Spacer(),
                                      IconButton(
                                          tooltip: 'Flag selected',
                                          onPressed: () => flagSelectedModal(),
                                          icon: const Icon(Icons.flag)),
                                      IconButton(
                                          tooltip: 'Delete selected',
                                          onPressed: () =>
                                              deleteSelectedModal(),
                                          icon: const Icon(Icons.delete)),
                                      IconButton(
                                          tooltip: 'Copy selected',
                                          onPressed: () => copySelectedModal(),
                                          icon: const Icon(Icons.copy)),
                                    ],
                                  )
                                : Row(
                                    children: [
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 8.0),
                                        child: CircleAvatar(
                                          backgroundColor:
                                              Colors.purple.shade300,
                                          child: const Text('A'),
                                        ),
                                      ),
                                      Expanded(
                                          child: Text(
                                        conversationId != null
                                            ? 'Conversation $conversationId'
                                            : 'Chat Assistant',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w600),
                                      )),
                                      IconButton(
                                          tooltip: 'New chat',
                                          onPressed: () => newChatModal(),
                                          icon: const Icon(Icons.add)),
                                      IconButton(
                                          tooltip: 'History',
                                          onPressed: () {
                                            Navigator.of(context).push(
                                                MaterialPageRoute(
                                                    builder: (_) =>
                                                        const ChatPage()));
                                          },
                                          icon: const Icon(Icons.history)),
                                      IconButton(
                                          tooltip: 'Copy conversation',
                                          onPressed: () =>
                                              copyConversationModal(),
                                          icon: const Icon(Icons.copy)),
                                    ],
                                  ),
                          ),
                          Container(
                              width: 40,
                              height: 4,
                              margin: const EdgeInsets.only(top: 12, bottom: 8),
                              decoration: BoxDecoration(
                                  color: Colors.grey[400],
                                  borderRadius: BorderRadius.circular(4))),
                          Expanded(
                            child: ListView.builder(
                                controller: sc,
                                itemCount: msgs.length,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                itemBuilder: (context, i) {
                                  final m = msgs[i];
                                  final from = m['from']?.toString() ?? 'bot';
                                  final text = m['text'] ?? '';
                                  final meta = (m['meta'] is Map)
                                      ? Map<String, dynamic>.from(m['meta'])
                                      : <String, dynamic>{};
                                  final senderName =
                                      (meta['fullName'] ?? meta['name'] ?? from)
                                          .toString();
                                  final createdAt = m['createdAt']?.toString();
                                  final isMe =
                                      uid != null && from == uid.toString();
                                  final isBot = !isMe &&
                                      (from == 'bot' || from == 'system');
                                  String timeLabel = '';
                                  if (createdAt != null) {
                                    try {
                                      final dt =
                                          DateTime.parse(createdAt).toLocal();
                                      timeLabel =
                                          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                                    } catch (_) {}
                                  }
                                  final id = (m['_id'] ??
                                          m['id'] ??
                                          m['createdAt'] ??
                                          i)
                                      .toString();
                                  final isSelected = selected.contains(id);
                                  return GestureDetector(
                                    onLongPress: () {
                                      setSt(() {
                                        if (selected.contains(id)) {
                                          selected.remove(id);
                                        } else {
                                          selected.add(id);
                                        }
                                      });
                                    },
                                    onSecondaryTapDown: (details) {
                                      // right-click: toggle selection and show menu
                                      final pos = details.globalPosition;
                                      setSt(() {
                                        if (selected.contains(id)) {
                                          selected.remove(id);
                                        } else {
                                          selected.add(id);
                                        }
                                      });
                                      showMenu<String>(
                                          context: context,
                                          position: RelativeRect.fromLTRB(
                                              pos.dx, pos.dy, pos.dx, pos.dy),
                                          items: [
                                            const PopupMenuItem(
                                                value: 'flag',
                                                child: Text('Flag')),
                                            const PopupMenuItem(
                                                value: 'delete',
                                                child: Text('Delete')),
                                          ]).then((value) {
                                        if (value == 'delete') {
                                          deleteSelectedModal();
                                        }
                                        if (value == 'flag') {
                                          flagSelectedModal();
                                        }
                                      });
                                    },
                                    onTap: () {
                                      if (selected.isNotEmpty) {
                                        setSt(() {
                                          if (selected.contains(id)) {
                                            selected.remove(id);
                                          } else {
                                            selected.add(id);
                                          }
                                        });
                                      }
                                    },
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          margin: const EdgeInsets.symmetric(
                                              vertical: 6),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Flexible(
                                                child: Column(
                                                  crossAxisAlignment: isMe
                                                      ? CrossAxisAlignment.start
                                                      : CrossAxisAlignment.end,
                                                  children: [
                                                    if (!isMe)
                                                      Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(
                                                                bottom: 4),
                                                        child: Text(senderName,
                                                            style: TextStyle(
                                                                fontSize: 12,
                                                                color:
                                                                    Colors.grey[
                                                                        700])),
                                                      ),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.all(
                                                              12),
                                                      decoration: BoxDecoration(
                                                        color: isBot
                                                            ? Colors.grey[200]
                                                            : (isMe
                                                                ? Theme.of(
                                                                        context)
                                                                    .colorScheme
                                                                    .primary
                                                                    .withOpacity(
                                                                        0.95)
                                                                : Colors
                                                                    .grey[300]),
                                                        borderRadius: isMe
                                                            ? const BorderRadius.only(
                                                                topLeft:
                                                                    Radius.circular(
                                                                        16),
                                                                topRight:
                                                                    Radius.circular(
                                                                        16),
                                                                bottomRight:
                                                                    Radius.circular(
                                                                        4),
                                                                bottomLeft:
                                                                    Radius.circular(
                                                                        16))
                                                            : const BorderRadius.only(
                                                                topLeft:
                                                                    Radius.circular(
                                                                        16),
                                                                topRight:
                                                                    Radius.circular(
                                                                        16),
                                                                bottomLeft:
                                                                    Radius.circular(
                                                                        4),
                                                                bottomRight:
                                                                    Radius.circular(16)),
                                                        boxShadow: [
                                                          BoxShadow(
                                                              color: Colors
                                                                  .black
                                                                  .withOpacity(
                                                                      0.05),
                                                              blurRadius: 3,
                                                              offset:
                                                                  const Offset(
                                                                      0, 1)),
                                                        ],
                                                        border: isSelected
                                                            ? Border.all(
                                                                color: Colors
                                                                    .orange,
                                                                width: 2)
                                                            : null,
                                                      ),
                                                      child: Text(text,
                                                          style: TextStyle(
                                                              color: (isBot ||
                                                                      !isMe)
                                                                  ? Colors
                                                                      .black87
                                                                  : Colors
                                                                      .white)),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              if (!isMe) ...[
                                                const SizedBox(width: 8),
                                                CircleAvatar(
                                                  radius: 14,
                                                  backgroundColor:
                                                      Colors.grey[300],
                                                  child: Text(
                                                    (from.isNotEmpty
                                                        ? from[0].toUpperCase()
                                                        : '?'),
                                                    style: const TextStyle(
                                                        fontSize: 12,
                                                        color: Colors.black87),
                                                  ),
                                                ),
                                              ]
                                            ],
                                          ),
                                        ),
                                        if (timeLabel.isNotEmpty)
                                          Align(
                                            alignment: isMe
                                                ? Alignment.centerLeft
                                                : Alignment.centerRight,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 4),
                                              child: Text(timeLabel,
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.grey[600])),
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                }),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 8),
                            child: Column(children: [
                              if (pendingAttachments.isNotEmpty)
                                Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    child: Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        children: pendingAttachments
                                            .asMap()
                                            .entries
                                            .map((e) {
                                          final idx = e.key;
                                          final att = e.value;
                                          return Chip(
                                            label:
                                                Text(att['filename'] ?? 'file'),
                                            onDeleted: () => setSt(() =>
                                                pendingAttachments
                                                    .removeAt(idx)),
                                          );
                                        }).toList())),
                              Row(children: [
                                Expanded(
                                    child: TextField(
                                        controller: ctl,
                                        textInputAction: TextInputAction.send,
                                        onSubmitted: (_) => send(),
                                        decoration: InputDecoration(
                                            hintText: 'Message...',
                                            border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(8)),
                                            isDense: true))),
                                const SizedBox(width: 8),
                                IconButton(
                                    tooltip: 'Attach file',
                                    onPressed: pickAndUploadAttachment,
                                    icon: const Icon(Icons.attach_file)),
                                const SizedBox(width: 6),
                                ElevatedButton(
                                    onPressed: send,
                                    child: const Icon(Icons.send))
                              ])
                            ]),
                          ),
                        ]));
                  }));
        });
      },
    );

    try {
      socket?.disconnect();
    } catch (e, st) {
      print('CHAT_ERROR: socket disconnect error: $e\n$st');
    }
    // ignore disconnect errors
  }

  @override
  Widget build(BuildContext context) {
    final displayed =
        _showAllFacilities ? _filtered : _filtered.take(5).toList();
    final extra = (!_showAllFacilities && _filtered.length > 5) ? 1 : 0;

    return Scaffold(
      drawer: const AppDrawer(),
      floatingActionButton: Stack(
        clipBehavior: Clip.none,
        children: [
          FloatingActionButton(
              heroTag: 'home_chat_fab',
              onPressed: _openChatBot,
              backgroundColor: Theme.of(context).colorScheme.secondary,
              tooltip: 'Chat with assistant',
              child: const Icon(Icons.chat_bubble_outline)),
          if (_chatUnreadCount > 0)
            Positioned(
              right: -4,
              top: -4,
              child: CircleAvatar(
                radius: 12,
                backgroundColor: Colors.redAccent,
                child: Text(
                  _chatUnreadCount > 99 ? '99+' : '$_chatUnreadCount',
                  style: const TextStyle(fontSize: 11, color: Colors.white),
                ),
              ),
            )
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: RefreshIndicator(
            onRefresh: _load,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                    child: Column(children: [
                  Row(children: [
                    IconButton(
                        onPressed: _openSearch,
                        icon: const Icon(Icons.search),
                        tooltip: 'Search'),
                    IconButton(
                        onPressed: _openFilters,
                        icon: const Icon(Icons.filter_list),
                        tooltip: 'Filters'),
                    IconButton(
                        onPressed: _showLocationInfo,
                        icon: const Icon(Icons.my_location),
                        tooltip: 'Location'),
                    IconButton(
                        onPressed: _refreshLocation,
                        icon: const Icon(Icons.refresh),
                        tooltip: 'Refresh'),
                    const Spacer(),
                    IconButton(
                        onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                                builder: (_) => const EmergencyPage())),
                        icon:
                            const Icon(Icons.warning, color: Colors.redAccent),
                        tooltip: 'Emergency')
                  ]),
                  const SizedBox(height: 8),
                  Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      child: ListTile(
                          leading: CircleAvatar(
                              radius: 22,
                              backgroundColor: Theme.of(context)
                                  .colorScheme
                                  .primary
                                  .withOpacity(0.12),
                              child: Icon(Icons.health_and_safety,
                                  color: Theme.of(context).colorScheme.primary,
                                  size: 22)),
                          title: Text(_currentTip()?['title'] ?? 'Health Tip'),
                          subtitle: Text(_currentTip()?['body'] ??
                              'Wash your hands frequently. Call ahead before visiting facilities.'),
                          trailing: TextButton(
                              onPressed: _currentTip() != null
                                  ? () => _showTipDetails(_currentTip()!)
                                  : null,
                              child: const Text('See more')))),
                  const SizedBox(height: 12),
                  SizedBox(
                      height: 110,
                      child: Stack(alignment: Alignment.center, children: [
                        PageView.builder(
                          controller: _adController,
                          itemCount: _ads.length,
                          itemBuilder: (context, idx) {
                            final ad = _ads[idx];
                            return Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: Container(
                                    decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                            colors: [
                                              Theme.of(context)
                                                  .colorScheme
                                                  .primary
                                                  .withOpacity(0.9),
                                              Theme.of(context)
                                                  .colorScheme
                                                  .secondary
                                                  .withOpacity(0.9)
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight),
                                        borderRadius: BorderRadius.circular(12),
                                        boxShadow: [
                                          BoxShadow(
                                              color: Colors.black
                                                  .withOpacity(0.08),
                                              blurRadius: 8,
                                              offset: const Offset(0, 4))
                                        ]),
                                    padding: const EdgeInsets.all(12),
                                    child: Row(children: [
                                      Expanded(
                                          child: InkWell(
                                              onTap: () => _showAdDetail(ad),
                                              child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Text(ad['title'] ?? '',
                                                        style: const TextStyle(
                                                            color: Colors.white,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            fontSize: 16)),
                                                    const SizedBox(height: 6),
                                                    Text(ad['subtitle'] ?? '',
                                                        style: const TextStyle(
                                                            color:
                                                                Colors.white70,
                                                            fontSize: 13))
                                                  ]))),
                                      const SizedBox(width: 8),
                                      Container(
                                          width: 64,
                                          height: 64,
                                          decoration: BoxDecoration(
                                              color: Colors.white24,
                                              borderRadius:
                                                  BorderRadius.circular(8)),
                                          child: const Icon(Icons.local_offer,
                                              color: Colors.white, size: 32))
                                    ])));
                          },
                        ),
                        Positioned(
                            left: 0,
                            child: IconButton(
                                icon: const Icon(Icons.chevron_left,
                                    color: Colors.white70, size: 32),
                                onPressed: () {
                                  if (!_adController.hasClients) return;
                                  final cur = (_adController.page ??
                                          _adController.initialPage)
                                      .round();
                                  final prev =
                                      (cur - 1 + _ads.length) % _ads.length;
                                  _adController.animateToPage(prev,
                                      duration:
                                          const Duration(milliseconds: 300),
                                      curve: Curves.easeInOut);
                                })),
                        Positioned(
                            right: 0,
                            child: IconButton(
                                icon: const Icon(Icons.chevron_right,
                                    color: Colors.white70, size: 32),
                                onPressed: () {
                                  if (!_adController.hasClients) return;
                                  final cur = (_adController.page ??
                                          _adController.initialPage)
                                      .round();
                                  final next = (cur + 1) % _ads.length;
                                  _adController.animateToPage(next,
                                      duration:
                                          const Duration(milliseconds: 300),
                                      curve: Curves.easeInOut);
                                })),
                      ])),
                  const SizedBox(height: 8)
                ])),
                if (_loading)
                  const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: CircularProgressIndicator()))
                else if (_filtered.isEmpty)
                  const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(child: Text('No facilities found')))
                else
                  SliverList(
                      delegate: SliverChildBuilderDelegate((ctx, i) {
                    if (i < displayed.length) {
                      final f = displayed[i];
                      final dist =
                          (f['distanceKm'] as double?)?.toStringAsFixed(2) ??
                              '-';
                      final type = (f['type'] ?? '').toString();
                      final isOpen = _isOpen(f);
                      return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Card(
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              elevation: 2,
                              child: InkWell(
                                  onTap: () => _showDetail(f),
                                  borderRadius: BorderRadius.circular(12),
                                  child: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.center,
                                          children: [
                                            Stack(
                                                alignment:
                                                    Alignment.bottomRight,
                                                children: [
                                                  CircleAvatar(
                                                      radius: 28,
                                                      backgroundColor:
                                                          type.toLowerCase() ==
                                                                  'hospital'
                                                              ? Colors.redAccent
                                                              : Colors
                                                                  .blueAccent,
                                                      child: Icon(
                                                          type.toLowerCase() ==
                                                                  'hospital'
                                                              ? Icons
                                                                  .local_hospital
                                                              : Icons
                                                                  .local_pharmacy,
                                                          color: Colors.white,
                                                          size: 28)),
                                                  if ((f['contactPerson'] ??
                                                          f['owner'] ??
                                                          '')
                                                      .toString()
                                                      .isNotEmpty)
                                                    Container(
                                                        width: 18,
                                                        height: 18,
                                                        margin: const EdgeInsets
                                                            .only(
                                                            right: 2,
                                                            bottom: 2),
                                                        decoration: BoxDecoration(
                                                            color:
                                                                Theme.of(context)
                                                                    .colorScheme
                                                                    .primary,
                                                            shape:
                                                                BoxShape.circle,
                                                            border: Border.all(
                                                                color: Colors
                                                                    .white,
                                                                width: 1.5)),
                                                        child: const Icon(
                                                            Icons.person,
                                                            size: 12,
                                                            color: Colors.white))
                                                ]),
                                            const SizedBox(width: 12),
                                            Expanded(
                                                child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                  Text(f['name'] ?? 'Unknown',
                                                      style: const TextStyle(
                                                          fontSize: 16,
                                                          fontWeight:
                                                              FontWeight.w600)),
                                                  const SizedBox(height: 6),
                                                  Text(
                                                      '${f['address'] ?? ''} • $dist km',
                                                      style: TextStyle(
                                                          color:
                                                              Colors.grey[600]))
                                                ])),
                                            const SizedBox(width: 8),
                                            Column(
                                                mainAxisSize: MainAxisSize.min,
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.end,
                                                children: [
                                                  Text(
                                                      isOpen
                                                          ? 'Open'
                                                          : 'Closed',
                                                      style: TextStyle(
                                                          color: isOpen
                                                              ? Colors.green
                                                              : Colors.red)),
                                                  const SizedBox(height: 8),
                                                  IconButton(
                                                      onPressed: () =>
                                                          _openDirections(f),
                                                      icon: const Icon(
                                                          Icons.directions))
                                                ])
                                          ])))));
                    }
                    return Center(
                        child: TextButton(
                            onPressed: () {
                              setState(() {
                                _showAllFacilities = true;
                              });
                            },
                            child: const Text('More facilities')));
                  }, childCount: displayed.length + extra)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
