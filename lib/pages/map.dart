import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../widgets/app_drawer.dart';
import '../widgets/top_notification.dart';
import '../tailwind.dart';

// Simple UpscalingTileProvider: use `dynamic` for options to avoid tight
// coupling to tile-layer option classes across flutter_map versions.
// Fixed UpscalingTileProvider with proper coordinate scaling
class UpscalingTileProvider extends TileProvider {
  final int maxNativeZoom;
  UpscalingTileProvider({this.maxNativeZoom = 18});

  @override
  ImageProvider getImage(dynamic coords, dynamic options) {
    // Ensure we have coordinates as integers for parent tile calculation
    final int x = (coords.x as num).floor();
    final int y = (coords.y as num).floor();
    final double z = (coords.z as num).toDouble();

    int parentZoom = maxNativeZoom;
    int parentX = x;
    int parentY = y;

    // If current zoom exceeds maxNativeZoom, find parent tile at maxNativeZoom
    if (z > maxNativeZoom) {
      final double scale = pow(2, z - maxNativeZoom).toDouble();
      parentX = (x / scale).floor();
      parentY = (y / scale).floor();
      parentZoom = maxNativeZoom;
    } else {
      parentZoom = z.floor();
    }

    // Build the tile URL using parent coordinates
    String url = (options?.urlTemplate ??
        'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png');

    // Handle subdomains
    final subs = (options?.subdomains ?? ['a', 'b', 'c']);
    final s = subs[(parentX + parentY) % subs.length];

    url = url
        .replaceAll('{s}', s)
        .replaceAll('{z}', parentZoom.toString())
        .replaceAll('{x}', parentX.toString())
        .replaceAll('{y}', parentY.toString());

    if (z > maxNativeZoom) {
      debugPrint(
          'Upscaling: z=$z → $parentZoom, ($x,$y) → ($parentX,$parentY)');
    }

    return NetworkImage(url);
  }

  @override
  String getTileUrl(dynamic coords, dynamic options) {
    final int x = (coords.x as num).floor();
    final int y = (coords.y as num).floor();
    final double z = (coords.z as num).toDouble();

    int parentZoom = maxNativeZoom;
    int parentX = x;
    int parentY = y;

    if (z > maxNativeZoom) {
      final double scale = pow(2, z - maxNativeZoom).toDouble();
      parentX = (x / scale).floor();
      parentY = (y / scale).floor();
      parentZoom = maxNativeZoom;
    } else {
      parentZoom = z.floor();
    }

    String url = (options?.urlTemplate ??
        'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png');

    final subs = (options?.subdomains ?? ['a', 'b', 'c']);
    final s = subs[(parentX + parentY) % subs.length];

    return url
        .replaceAll('{s}', s)
        .replaceAll('{z}', parentZoom.toString())
        .replaceAll('{x}', parentX.toString())
        .replaceAll('{y}', parentY.toString());
  }
}

enum ConnectionStatus { connecting, connected, disconnected }

class MapPage extends StatefulWidget {
  final LatLng? from;
  final LatLng? to;
  const MapPage({super.key, this.from, this.to});

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  LatLng?
      _deviceLocation; // location fetched on-device when widget.from is null
  double? _deviceAccuracyMeters;
  DateTime? _deviceTimestamp;
  final bool _preferDevice =
      false; // allow forcing device location over widget.from

  ConnectionStatus _connStatus = ConnectionStatus.connecting;
  late Future<void> _appInitFuture;
  Timer? _connRetryTimer;
  List<Map<String, dynamic>> _all = [];
  final MapController _mapController = MapController();
  double _zoom = 10.0;
  LatLng? _mapCenter;
  final double _minMapZoom = 10.0;
  // Allow higher zoom range; tiles will be upscaled above provider native zoom.
  final double _maxMapZoom = 22.0;
  List<LatLng> _routePoints = [];
  bool _loadingRoute = false;
  double? _routeDistanceMeters;
  double? _routeDurationSec;
  bool _isFullScreen = false;
  final bool _showLeftPanel = true;
  // Live tracking
  bool _isTracking = false;
  StreamSubscription<Position>? _trackingSub;
  double? _remainingMeters;
  int? _nearestRouteIndex;

  // Hover label overlay for mouse devices
  OverlayEntry? _hoverOverlay;
  Map<String, dynamic>? _selectedFacility;
  bool _showOnlySelected = false;

  void _showHoverLabel(String text, Offset globalPos) {
    _hideHoverLabel();
    final overlay = OverlayEntry(builder: (ctx) {
      // Clamp to screen
      final screen = MediaQuery.of(context).size;
      final left = (globalPos.dx + 12).clamp(8.0, screen.width - 160.0);
      final top = (globalPos.dy + 12).clamp(8.0, screen.height - 48.0);
      return Positioned(
        left: left,
        top: top,
        child: Material(
          color: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black87,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 6)
              ],
            ),
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white, fontSize: 12),
              child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis),
            ),
          ),
        ),
      );
    });
    Overlay.of(context).insert(overlay);
    _hoverOverlay = overlay;
  }

  void _showFacilityHover(Map<String, dynamic> f, Offset globalPos) {
    _hideHoverLabel();
    final overlay = OverlayEntry(builder: (ctx) {
      final screen = MediaQuery.of(context).size;
      final left = (globalPos.dx + 12).clamp(8.0, screen.width - 220.0);
      final top = (globalPos.dy + 12).clamp(8.0, screen.height - 140.0);
      return Positioned(
        left: left,
        top: top,
        child: Material(
          child: Container(
            width: 200,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 8)
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(f['name'] ?? 'Facility',
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(f['address'] ?? f['location']?.toString() ?? '',
                    maxLines: 3, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton(
                        onPressed: () {
                          _hideHoverLabel();
                          _showFacilityDetails(f);
                        },
                        child: const Text('More')),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.directions),
                      onPressed: () async {
                        _hideHoverLabel();
                        final ll = _coordsToLatLng(f);
                        final from = _correctedFrom;
                        if (ll != null && from != null) {
                          _selectFacilityAndRoute(f, ll);
                        } else {
                          TopNotification.show(context,
                              message: 'Origin or destination not available');
                        }
                      },
                    )
                  ],
                )
              ],
            ),
          ),
        ),
      );
    });
    Overlay.of(context).insert(overlay);
    _hoverOverlay = overlay;
  }

  void _hideHoverLabel() {
    try {
      _hoverOverlay?.remove();
    } catch (_) {}
    _hoverOverlay = null;
  }

  void _selectFacilityAndRoute(Map<String, dynamic> f, LatLng dest) async {
    // toggle selection: selecting same clears
    final id = f['_id'] ?? f['id'];
    if (_selectedFacility != null &&
        (_selectedFacility?['_id'] ?? _selectedFacility?['id']) == id) {
      setState(() {
        _selectedFacility = null;
        _showOnlySelected = false;
        _routePoints = [];
        _routeDistanceMeters = null;
        _routeDurationSec = null;
      });
      return;
    }

    setState(() {
      _selectedFacility = f;
      _showOnlySelected = true;
    });

    final from = _correctedFrom;
    if (from != null) {
      _fitToBounds(from, dest);
      await _fetchRoute(from, dest);
    } else {
      TopNotification.show(context, message: 'Could not get origin location');
    }
  }

  void _showFacilityDetails(Map<String, dynamic> f) {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) {
          final phone = (f['phone'] ?? f['phones'] ?? f['phone1'])?.toString();
          final email = f['email']?.toString();
          final website = f['website']?.toString();
          final address = f['address']?.toString() ?? f['location']?.toString();
          return Padding(
            padding:
                EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Expanded(
                        child: Text(f['name'] ?? 'Facility',
                            style: const TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold))),
                    IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close))
                  ]),
                  if (address != null) ...[
                    Text(address),
                    const SizedBox(height: 8),
                  ],
                  if (phone != null)
                    ListTile(
                        leading: const Icon(Icons.phone),
                        title: Text(phone),
                        trailing: TextButton(
                            onPressed: () => launchUrlString('tel:$phone'),
                            child: const Text('Call'))),
                  if (email != null)
                    ListTile(
                        leading: const Icon(Icons.email),
                        title: Text(email),
                        trailing: TextButton(
                            onPressed: () => launchUrlString('mailto:$email'),
                            child: const Text('Email'))),
                  if (website != null)
                    ListTile(
                        leading: const Icon(Icons.link),
                        title: Text(website),
                        trailing: TextButton(
                            onPressed: () => launchUrlString(website),
                            child: const Text('Open'))),
                  Row(children: [
                    Expanded(
                        child: ElevatedButton.icon(
                            onPressed: () {
                              final ll = _coordsToLatLng(f);
                              final from = _correctedFrom;
                              if (ll != null && from != null) {
                                _selectFacilityAndRoute(f, ll);
                                Navigator.of(ctx).pop();
                              } else {
                                TopNotification.show(context,
                                    message:
                                        'Origin or destination not available');
                              }
                            },
                            icon: const Icon(Icons.directions),
                            label: const Text('Directions'))),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                        onPressed: () {
                          final ll = _coordsToLatLng(f);
                          if (ll != null) {
                            _openInMaps({
                              'location': {
                                'coordinates': [ll.longitude, ll.latitude]
                              }
                            });
                          }
                        },
                        icon: const Icon(Icons.map),
                        label: const Text('Open in Maps')),
                  ]),
                  const SizedBox(height: 12),
                ],
              ),
            ),
          );
        });
  }

  // Track coordinates for debugging
  LatLng? _debugFrom;
  LatLng? _debugTo;

  LatLng? get _correctedFrom {
    LatLng? result;

    if (_preferDevice && _deviceLocation != null) {
      result = _deviceLocation;
    } else if (widget.from != null) {
      result = widget.from;
    } else {
      result = _deviceLocation;
    }

    if (result != null) {
      result = _fixSwappedCoordinates(result);
      _debugFrom = result;
    }
    return result;
  }

  LatLng? get _correctedTo {
    if (widget.to == null) return null;
    final result = _fixSwappedCoordinates(widget.to!);
    _debugTo = result;
    return result;
  }

  num? _toNum(dynamic v) {
    if (v == null) return null;
    if (v is num) return v;
    if (v is String) return num.tryParse(v);
    return null;
  }

  LatLng? _coordsToLatLng(Map<String, dynamic> f) {
    try {
      // DEBUG: Print raw facility data
      debugPrint('=== Processing facility: ${f['name']} ===');

      // FIRST: Try common field names directly (most reliable)
      if (f['latitude'] != null && f['longitude'] != null) {
        final lat = _toNum(f['latitude']);
        final lon = _toNum(f['longitude']);
        if (lat != null && lon != null) {
          debugPrint(
              'Using direct latitude/longitude fields: lat=$lat, lon=$lon');
          return LatLng(lat.toDouble(), lon.toDouble());
        }
      }

      if (f['lat'] != null && f['lng'] != null) {
        final lat = _toNum(f['lat']);
        final lng = _toNum(f['lng']);
        if (lat != null && lng != null) {
          debugPrint('Using lat/lng fields: lat=$lat, lng=$lng');
          return LatLng(lat.toDouble(), lng.toDouble());
        }
      }

      // SECOND: Try location.coordinates
      final loc = f['location'];
      if (loc is Map && loc['coordinates'] is List) {
        final coords = loc['coordinates'] as List;
        debugPrint('Raw coordinates array: $coords');

        if (coords.length >= 2) {
          final val1 = _toNum(coords[0]);
          final val2 = _toNum(coords[1]);

          if (val1 != null && val2 != null) {
            debugPrint('Coordinate values: val1=$val1, val2=$val2');

            // Detect ordering: many records use [lon, lat] while others use [lat, lon].
            // If the first value is outside latitude bounds (-90..90) but within
            // longitude bounds (-180..180), treat it as longitude and swap.
            final firstLooksLikeLon =
                (val1.abs() > 90 && val1.abs() <= 180 && val2.abs() <= 90);
            if (firstLooksLikeLon) {
              return LatLng(val2.toDouble(), val1.toDouble());
            }
            // Otherwise assume [lat, lon]
            return LatLng(val1.toDouble(), val2.toDouble());
          }
        }
      }

      // THIRD: Try location.lat/lng
      if (loc is Map) {
        if (loc['lat'] != null && loc['lng'] != null) {
          final lat = _toNum(loc['lat']);
          final lng = _toNum(loc['lng']);
          if (lat != null && lng != null) {
            debugPrint('Using location.lat/lng: lat=$lat, lng=$lng');
            return LatLng(lat.toDouble(), lng.toDouble());
          }
        }
      }
    } catch (e) {
      debugPrint('coordsToLatLng error: $e');
    }
    return null;
  }

  Future<void> _initApp() async {
    await _checkConnection();
    await _ensureDeviceLocation();
    await _load();
  }

  Future<void> _ensureDeviceLocation() async {
    try {
      LocationPermission status = await Geolocator.checkPermission();
      if (status == LocationPermission.denied) {
        status = await Geolocator.requestPermission();
      }
      if (status == LocationPermission.deniedForever ||
          status == LocationPermission.denied) {
        // cannot get location
        return;
      }

      // Try to get a high-accuracy current position with timeout
      Position? p;
      try {
        p = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high,
            timeLimit: const Duration(seconds: 8));
      } catch (_) {
        // Fallback to last known position if current fails/timeout
        p = await Geolocator.getLastKnownPosition();
      }

      if (p != null) {
        final pos = p;
        setState(() {
          _deviceLocation = LatLng(pos.latitude, pos.longitude);
          _deviceAccuracyMeters = pos.accuracy;
          _deviceTimestamp = pos.timestamp.toLocal() ?? DateTime.now();
        });
        // If accuracy is poor, attempt to listen briefly for better fix
        if ((_deviceAccuracyMeters ?? double.infinity) > 100) {
          final stream = Geolocator.getPositionStream(
              locationSettings: const LocationSettings(
                  accuracy: LocationAccuracy.high, distanceFilter: 0));
          late final StreamSubscription<Position> sub;
          sub = stream.listen((pos) {
            if (mounted) {
              setState(() {
                _deviceLocation = LatLng(pos.latitude, pos.longitude);
                _deviceAccuracyMeters = pos.accuracy;
                _deviceTimestamp = pos.timestamp.toLocal() ?? DateTime.now();
              });
            }
            if ((_deviceAccuracyMeters ?? double.infinity) <= 50) {
              sub.cancel();
            }
          });
          // cancel after 6 seconds if still running
          Future.delayed(const Duration(seconds: 6), () => sub.cancel());
        }
      }
    } catch (e) {
      debugPrint('Device location error: $e');
    }
  }

  @override
  void initState() {
    super.initState();
    _appInitFuture = _initApp();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final from = _correctedFrom;
      final to = _correctedTo;
      if (from != null && to != null) {
        _fitToBounds(from, to);
        _fetchRoute(from, to);
      }
    });
  }

  @override
  void dispose() {
    _connRetryTimer?.cancel();
    _connRetryTimer = null;
    _trackingSub?.cancel();
    _trackingSub = null;
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant MapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldFrom = oldWidget.from;
    final oldTo = oldWidget.to;
    final newFrom = widget.from;
    final newTo = widget.to;
    final changed = (oldFrom != newFrom) || (oldTo != newTo);
    if (changed) {
      if (newFrom != null && newTo != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final from = _correctedFrom!;
          final to = _correctedTo!;
          _fitToBounds(from, to);
          _fetchRoute(from, to);
        });
      } else {
        if (mounted) {
          setState(() {
            _routePoints = [];
            _routeDistanceMeters = null;
            _routeDurationSec = null;
          });
        }
      }
    }
  }

  Future<void> _fetchRoute(LatLng a, LatLng b) async {
    setState(() => _loadingRoute = true);
    try {
      // Log coordinates for debugging
      debugPrint('=== ROUTE REQUEST ===');
      debugPrint('From: ${a.latitude}, ${a.longitude}');
      debugPrint('To: ${b.latitude}, ${b.longitude}');

      final url = Uri.parse(
          'https://router.project-osrm.org/route/v1/driving/${a.longitude},${a.latitude};${b.longitude},${b.latitude}?overview=full&geometries=geojson');
      final resp = await http.get(url).timeout(const Duration(seconds: 8));
      if (resp.statusCode == 200) {
        final jsonBody = jsonDecode(resp.body) as Map<String, dynamic>;
        final routes = jsonBody['routes'] as List<dynamic>?;
        if (routes != null && routes.isNotEmpty) {
          final r0 = routes[0] as Map<String, dynamic>;
          _routeDistanceMeters = (r0['distance'] is num)
              ? (r0['distance'] as num).toDouble()
              : null;
          _routeDurationSec = (r0['duration'] is num)
              ? (r0['duration'] as num).toDouble()
              : null;
          final geometry = r0['geometry'] as Map<String, dynamic>?;
          if (geometry != null && geometry['coordinates'] is List) {
            final coords = geometry['coordinates'] as List;
            _routePoints = coords.map((c) {
              final lon = (c[0] as num).toDouble();
              final lat = (c[1] as num).toDouble();
              return LatLng(lat, lon);
            }).toList();
          }

          // Log the calculated distance
          if (_routeDistanceMeters != null) {
            debugPrint('Route distance: ${_routeDistanceMeters! / 1000} km');
          }
        }
      } else {
        // Fallback: create a straight line if API fails
        _routePoints = [a, b];
      }
    } catch (_) {
      // Fallback: create a straight line if API fails
      _routePoints = [a, b];
    }
    if (mounted) setState(() => _loadingRoute = false);
  }

  Future<void> _load() async {
    final bases = ['https://backend-6tzt.onrender.com'];
    for (final b in bases) {
      try {
        final baseUri = Uri.tryParse(b);
        if (baseUri == null || baseUri.host.isEmpty) continue;
        final uri = baseUri.replace(
          path: '${baseUri.path.replaceAll(RegExp(r'/$'), '')}/api/facilities',
        );
        final r = await http.get(uri).timeout(const Duration(seconds: 6));
        if (r.statusCode == 200) {
          final data = jsonDecode(r.body) as List<dynamic>;
          setState(() {
            _all =
                data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
          });

          // Debug: Print first facility to verify
          if (_all.isNotEmpty) {
            final first = _all.first;
            final ll = _coordsToLatLng(first);
            debugPrint('=== FIRST FACILITY VERIFICATION ===');
            debugPrint('Name: ${first['name']}');
            debugPrint('Full data: ${jsonEncode(first)}');
            if (ll != null) {
              debugPrint('Parsed coordinates: ${ll.latitude}, ${ll.longitude}');
              // Calculate distance from current location if available
              if (widget.from != null) {
                final distance = _calculateDistance(widget.from!, ll);
                debugPrint(
                    'Distance from current location: ${distance.toStringAsFixed(2)} km');
              }
            }
            debugPrint('==================================');
          }

          return;
        }
      } catch (_) {}
    }
    setState(() {
      _all = [];
    });
  }

  // Helper function to calculate distance between two points
  double _calculateDistance(LatLng point1, LatLng point2) {
    const R = 6371.0; // Earth's radius in kilometers

    final lat1 = point1.latitude * (pi / 180.0);
    final lon1 = point1.longitude * (pi / 180.0);
    final lat2 = point2.latitude * (pi / 180.0);
    final lon2 = point2.longitude * (pi / 180.0);

    final dlat = lat2 - lat1;
    final dlon = lon2 - lon1;

    final a = sin(dlat / 2) * sin(dlat / 2) +
        cos(lat1) * cos(lat2) * sin(dlon / 2) * sin(dlon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return R * c;
  }

  // Ensure coordinates are lat,lon (not swapped). Simple heuristic: if
  // latitude is outside [-90,90] but longitude is within that range, swap.
  LatLng _fixSwappedCoordinates(LatLng p) {
    try {
      final lat = p.latitude;
      final lon = p.longitude;
      if ((lat.abs() > 90 && lon.abs() <= 90) ||
          (lat.abs() <= 90 && lon.abs() > 180)) {
        return LatLng(lon, lat);
      }
    } catch (_) {}
    return p;
  }

  // Check internet connectivity and update connection status. If connected
  // and from/to exist, attempt to fetch route.
  Future<void> _checkConnection() async {
    bool connected = false;
    try {
      final c = await Connectivity().checkConnectivity();
      connected = c != ConnectivityResult.none;
    } catch (_) {
      connected = false;
    }

    if (!connected) {
      try {
        final resp = await http
            .get(Uri.parse('https://www.google.com/generate_204'))
            .timeout(const Duration(seconds: 4));
        connected = resp.statusCode == 204 || resp.statusCode == 200;
      } catch (_) {
        connected = false;
      }
    }

    if (!mounted) return;
    if (connected) {
      _connRetryTimer?.cancel();
      _connRetryTimer = null;
      setState(() => _connStatus = ConnectionStatus.connected);
      final from = _correctedFrom;
      final to = _correctedTo;
      if (from != null && to != null) {
        if (_routePoints.isEmpty || _routeDistanceMeters == null) {
          await _fetchRoute(from, to);
        }
      }
    } else {
      setState(() => _connStatus = ConnectionStatus.disconnected);
      if (_connRetryTimer == null || !_connRetryTimer!.isActive) {
        _connRetryTimer = Timer.periodic(const Duration(seconds: 5), (_) async {
          await _checkConnection();
        });
      }
    }
  }

  // Compute closest point on a polyline (route) to a given point p.
  LatLng _closestPointOnPolyline(LatLng p, List<LatLng> poly) {
    if (poly.isEmpty) return p;
    double bestDist = double.infinity;
    LatLng bestPoint = poly.first;

    double sq(double x) => x * x;

    for (var i = 0; i < poly.length - 1; i++) {
      final a = poly[i];
      final b = poly[i + 1];
      // treat lat/lng as Cartesian for projection (sufficient for short distances)
      final vx = b.longitude - a.longitude;
      final vy = b.latitude - a.latitude;
      final wx = p.longitude - a.longitude;
      final wy = p.latitude - a.latitude;
      final segLen2 = vx * vx + vy * vy;
      double t = 0.0;
      if (segLen2 > 0) t = ((wx * vx) + (wy * vy)) / segLen2;
      if (t < 0) t = 0;
      if (t > 1) t = 1;
      final projLon = a.longitude + t * vx;
      final projLat = a.latitude + t * vy;
      final d2 = sq(projLat - p.latitude) + sq(projLon - p.longitude);
      if (d2 < bestDist) {
        bestDist = d2;
        bestPoint = LatLng(projLat, projLon);
      }
    }
    return bestPoint;
  }

  // Compute closest point and index on polyline. Returns pair (point, index)
  Map<String, dynamic> _closestPointAndIndex(LatLng p, List<LatLng> poly) {
    if (poly.isEmpty) return {'point': p, 'index': 0};
    double bestDist = double.infinity;
    LatLng bestPoint = poly.first;
    int bestIndex = 0;

    double sq(double x) => x * x;

    for (var i = 0; i < poly.length - 1; i++) {
      final a = poly[i];
      final b = poly[i + 1];
      final vx = b.longitude - a.longitude;
      final vy = b.latitude - a.latitude;
      final wx = p.longitude - a.longitude;
      final wy = p.latitude - a.latitude;
      final segLen2 = vx * vx + vy * vy;
      double t = 0.0;
      if (segLen2 > 0) t = ((wx * vx) + (wy * vy)) / segLen2;
      if (t < 0) t = 0;
      if (t > 1) t = 1;
      final projLon = a.longitude + t * vx;
      final projLat = a.latitude + t * vy;
      final d2 = sq(projLat - p.latitude) + sq(projLon - p.longitude);
      if (d2 < bestDist) {
        bestDist = d2;
        bestPoint = LatLng(projLat, projLon);
        bestIndex = i;
      }
    }
    return {'point': bestPoint, 'index': bestIndex};
  }

  double _distanceMetersBetween(LatLng a, LatLng b) {
    return _calculateDistance(a, b) * 1000.0;
  }

  double _remainingMetersFromIndex(int idx, LatLng closestPoint) {
    if (_routePoints.isEmpty) return 0.0;
    double rem = 0.0;
    // distance from closestPoint to next point
    final nextIndex = idx + 1;
    if (nextIndex < _routePoints.length) {
      rem += _distanceMetersBetween(closestPoint, _routePoints[nextIndex]);
      for (var i = nextIndex; i < _routePoints.length - 1; i++) {
        rem += _distanceMetersBetween(_routePoints[i], _routePoints[i + 1]);
      }
    }
    return rem;
  }

  void _updateRouteProgress() {
    if (_routePoints.isEmpty || _deviceLocation == null) return;
    final res = _closestPointAndIndex(_deviceLocation!, _routePoints);
    final LatLng closest = res['point'] as LatLng;
    final int idx = res['index'] as int;
    final double remain = _distanceMetersBetween(_deviceLocation!, closest) +
        _remainingMetersFromIndex(idx, closest);
    setState(() {
      _nearestRouteIndex = idx;
      _remainingMeters = remain;
    });
  }

  Future<void> _startLiveTracking() async {
    await _ensureDeviceLocation();
    if (_deviceLocation == null) {
      TopNotification.show(context,
          message: 'Could not obtain device location');
      return;
    }
    _trackingSub?.cancel();
    _trackingSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.best, distanceFilter: 5),
    ).listen((pos) {
      if (!mounted) return;
      setState(() {
        _deviceLocation = LatLng(pos.latitude, pos.longitude);
        _deviceAccuracyMeters = pos.accuracy;
        _deviceTimestamp = pos.timestamp.toLocal() ?? DateTime.now();
      });
      _updateRouteProgress();
      try {
        final follow = _fixSwappedCoordinates(_deviceLocation!);
        _mapController.move(follow, _zoom);
      } catch (_) {}
    }, onError: (e) {
      debugPrint('Tracking error: $e');
    });
    setState(() => _isTracking = true);
    _updateRouteProgress();
  }

  void _stopLiveTracking() {
    _trackingSub?.cancel();
    _trackingSub = null;
    setState(() {
      _isTracking = false;
      _remainingMeters = null;
      _nearestRouteIndex = null;
    });
  }

  List<Marker> _connectorMarkersBetween(LatLng a, LatLng b, {int dots = 6}) {
    final markers = <Marker>[];
    for (var i = 1; i <= dots; i++) {
      final t = i / (dots + 1);
      final lat = a.latitude + (b.latitude - a.latitude) * t;
      final lon = a.longitude + (b.longitude - a.longitude) * t;
      markers.add(Marker(
        width: 8,
        height: 8,
        point: LatLng(lat, lon),
        child: Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: Colors.grey.withOpacity(0.9),
            shape: BoxShape.circle,
          ),
        ),
      ));
    }
    return markers;
  }

  void _openInMaps(Map<String, dynamic> f) async {
    try {
      final ll = _coordsToLatLng(f);
      if (ll != null) {
        final url =
            'https://www.google.com/maps/search/?api=1&query=${ll.latitude},${ll.longitude}';
        if (await canLaunchUrlString(url)) {
          await launchUrlString(url);
        }
      }
    } catch (_) {}
  }

  void _fitToBounds(LatLng a, LatLng b) {
    final bounds = LatLngBounds.fromPoints([a, b]);
    // Calculate center
    final center = bounds.center;
    // Calculate zoom to fit both points (approximate)
    double zoom = _zoom;
    try {
      // This is a rough estimate; for more accuracy, use a plugin or calculate based on map size.
      final latDiff = (bounds.north - bounds.south).abs();
      final lngDiff = (bounds.east - bounds.west).abs();
      zoom = 12.0;
      if (latDiff > 10 || lngDiff > 10) {
        zoom = 6.0;
      } else if (latDiff > 5 || lngDiff > 5) {
        zoom = 8.0;
      } else if (latDiff > 1 || lngDiff > 1) {
        zoom = 10.0;
      } else if (latDiff > 0.2 || lngDiff > 0.2) {
        zoom = 13.0;
      } else {
        zoom = 15.0;
      }
    } catch (_) {}
    _mapController.move(center, zoom);
  }

  void _showMoreFacilities(List<Map<String, dynamic>> facilities) {
    showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (ctx) {
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.75,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Row(children: [
                    const Expanded(
                      child: Text(
                        'Facilities',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ]),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    itemCount: facilities.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final f = facilities[i];
                      final ll = _coordsToLatLng(f);
                      final hasCoords = ll != null;
                      final fixed =
                          ll == null ? null : _fixSwappedCoordinates(ll);
                      return ListTile(
                        title: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(f['name'] ?? 'Unknown'),
                            const SizedBox(height: 4),
                            Text(
                              'ID: ${f['_id'] ?? f['id'] ?? '-'}',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                        subtitle: Text(hasCoords
                            ? '${ll.latitude.toStringAsFixed(6)}, ${ll.longitude.toStringAsFixed(6)}'
                            : 'No coordinates'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.center_focus_strong),
                              onPressed: hasCoords
                                  ? () {
                                      _mapController.move(fixed!, _zoom);
                                      Navigator.of(ctx).pop();
                                    }
                                  : null,
                              tooltip: 'Center on map',
                            ),
                            IconButton(
                              icon: const Icon(Icons.directions),
                              onPressed: hasCoords && _correctedFrom != null
                                  ? () {
                                      final dest = fixed!;
                                      final origin = _correctedFrom!;
                                      _fitToBounds(origin, dest);
                                      _fetchRoute(origin, dest);
                                      Navigator.of(ctx).pop();
                                    }
                                  : null,
                              tooltip: 'Get directions',
                            ),
                            IconButton(
                              icon: const Icon(Icons.map),
                              onPressed: () => _openInMaps(f),
                              tooltip: 'Open in Maps',
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        });
  }

  Widget _leftPanelButton(IconData icon, String label, VoidCallback onPressed) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(96, 36),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: 16),
      label: Text(label, style: const TextStyle(fontSize: 12)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final from = _correctedFrom;
    final to = _correctedTo;
    final bool isDirections = from != null && to != null;

    // Debug print for coordinates
    debugPrint('=== BUILD DEBUG ===');
    debugPrint(
        'widget.from: ${widget.from?.latitude}, ${widget.from?.longitude}');
    debugPrint(
        '_deviceLocation: ${_deviceLocation?.latitude}, ${_deviceLocation?.longitude}');
    debugPrint('_correctedFrom: ${from?.latitude}, ${from?.longitude}');
    debugPrint('_correctedTo: ${to?.latitude}, ${to?.longitude}');
    debugPrint('_preferDevice: $_preferDevice');
    if (from != null && to != null) {
      final distance = _calculateDistance(from, to);
      debugPrint('Direct distance: ${distance.toStringAsFixed(2)} km');
    }
    debugPrint('==================');

    final markers = <Marker>[];
    if (from != null && !_showOnlySelected) {
      final p = _fixSwappedCoordinates(from);
      markers.add(
        Marker(
          width: 40.0,
          height: 40.0,
          point: p,
          child: MouseRegion(
            onEnter: (e) => _showHoverLabel(
                'Your location${_deviceAccuracyMeters != null ? ' — ${_deviceAccuracyMeters!.toStringAsFixed(0)} m accuracy' : ''}',
                e.position),
            onHover: (e) => _showHoverLabel(
                'Your location${_deviceAccuracyMeters != null ? ' — ${_deviceAccuracyMeters!.toStringAsFixed(0)} m accuracy' : ''}',
                e.position),
            onExit: (_) => _hideHoverLabel(),
            child: Tooltip(
              message:
                  'Your location${_deviceAccuracyMeters != null ? ' — ${_deviceAccuracyMeters!.toStringAsFixed(0)} m accuracy' : ''}',
              child: const Icon(Icons.person_pin_circle,
                  color: Colors.green, size: 40),
            ),
          ),
        ),
      );
    }
    if (to != null) {
      final p = _fixSwappedCoordinates(to);
      markers.add(
        Marker(
          width: 40.0,
          height: 40.0,
          point: p,
          child: MouseRegion(
            onEnter: (e) => _showHoverLabel(
                'Destination: ${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}',
                e.position),
            onHover: (e) => _showHoverLabel(
                'Destination: ${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}',
                e.position),
            onExit: (_) => _hideHoverLabel(),
            child: Tooltip(
              message:
                  'Destination: ${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}',
              child: const Icon(Icons.location_on, color: Colors.red, size: 40),
            ),
          ),
        ),
      );
    }

    // Add facility markers. If _showOnlySelected is true, render only the selected facility.
    if (_showOnlySelected && _selectedFacility != null) {
      try {
        final f = _selectedFacility!;
        final ll = _coordsToLatLng(f);
        if (ll != null) {
          final fixed = _fixSwappedCoordinates(ll);
          markers.add(Marker(
            width: 44,
            height: 44,
            point: fixed,
            child: MouseRegion(
              onEnter: (e) => _showFacilityHover(f, e.position),
              onHover: (e) => _showFacilityHover(f, e.position),
              onExit: (_) => _hideHoverLabel(),
              child: GestureDetector(
                onTap: () => _showFacilityDetails(f),
                child: Tooltip(
                  message: f['name'] ?? 'Facility',
                  child: Icon(Icons.medical_services,
                      color: Colors.blueAccent, size: 40),
                ),
              ),
            ),
          ));
        }
      } catch (_) {}
    } else {
      for (final f in _all) {
        try {
          final ll = _coordsToLatLng(f);
          if (ll != null) {
            final fixed = _fixSwappedCoordinates(ll);
            final fid = f['_id'] ?? f['id'];

            final isSelected = _selectedFacility != null &&
                (_selectedFacility?['_id'] ?? _selectedFacility?['id']) == fid;

            markers.add(Marker(
              width: 44,
              height: 44,
              point: fixed,
              child: MouseRegion(
                onEnter: (e) => _showFacilityHover(f, e.position),
                onHover: (e) => _showFacilityHover(f, e.position),
                onExit: (_) => _hideHoverLabel(),
                child: GestureDetector(
                  onTap: () {
                    // On mobile, show details sheet
                    _showFacilityDetails(f);
                  },
                  child: Tooltip(
                    message: f['name'] ?? 'Facility',
                    child: Icon(Icons.medical_services,
                        color: isSelected ? Colors.blueAccent : Colors.green,
                        size: isSelected ? 40 : 32),
                  ),
                ),
              ),
            ));
          }
        } catch (_) {
          // skip invalid facility entry
        }
      }
    }

    final polylines = <Polyline>[];
    if (_routePoints.isNotEmpty) {
      polylines.add(
        Polyline(
          points: _routePoints,
          strokeWidth: 4.0,
          color: Colors.blueAccent,
        ),
      );
      // Draw connector from destination to nearest route point if destination is off-route
      if (to != null) {
        final dest = _fixSwappedCoordinates(to);
        final nearest = _closestPointOnPolyline(dest, _routePoints);
        // If the nearest point is meaningfully different, draw a small connector
        final dlat = (nearest.latitude - dest.latitude).abs();
        final dlon = (nearest.longitude - dest.longitude).abs();
        if (dlat > 0.00001 || dlon > 0.00001) {
          polylines.add(Polyline(
              points: [dest, nearest],
              strokeWidth: 2.0,
              color: Colors.grey.withOpacity(0.9)));
          markers.addAll(_connectorMarkersBetween(dest, nearest, dots: 6));
        }
      }
      // Draw connector from origin to nearest route point if origin is off-route
      if (from != null) {
        final orig = _fixSwappedCoordinates(from);
        final nearestO = _closestPointOnPolyline(orig, _routePoints);
        final dlatO = (nearestO.latitude - orig.latitude).abs();
        final dlonO = (nearestO.longitude - orig.longitude).abs();
        if (dlatO > 0.00001 || dlonO > 0.00001) {
          polylines.add(Polyline(
              points: [orig, nearestO],
              strokeWidth: 2.0,
              color: Colors.grey.withOpacity(0.9)));
          markers.addAll(_connectorMarkersBetween(orig, nearestO, dots: 6));
        }
      }
      // Add a midpoint marker so users can hover the route and see info
      final midIndex = (_routePoints.length / 2).floor();
      final mid = _routePoints[midIndex];
      markers.add(Marker(
        width: 24,
        height: 24,
        point: mid,
        child: MouseRegion(
          onEnter: (e) => _showHoverLabel(
              _routeDistanceMeters != null
                  ? '${(_routeDistanceMeters! / 1000).toStringAsFixed(2)} km route'
                  : 'Route',
              e.position),
          onHover: (e) => _showHoverLabel(
              _routeDistanceMeters != null
                  ? '${(_routeDistanceMeters! / 1000).toStringAsFixed(2)} km route'
                  : 'Route',
              e.position),
          onExit: (_) => _hideHoverLabel(),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.8),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 4)
              ],
            ),
            width: 12,
            height: 12,
          ),
        ),
      ));
    } else if (from != null && to != null && !_loadingRoute) {
      polylines.add(
        Polyline(
          points: [from, to],
          strokeWidth: 2.0,
          color: const Color.fromRGBO(33, 150, 243, 0.6),
        ),
      );
    }

    return FutureBuilder<void>(
      future: _appInitFuture,
      builder: (ctx, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        return Scaffold(
            drawer: const AppDrawer(),
            body: SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Builder(builder: (ctx) {
                          final canPop = Navigator.of(ctx).canPop();
                          if (canPop || isDirections) {
                            return IconButton(
                              icon: const Icon(Icons.arrow_back),
                              onPressed: () {
                                if (Navigator.of(ctx).canPop()) {
                                  Navigator.of(ctx).pop();
                                }
                              },
                            );
                          }
                          return const SizedBox.shrink();
                        }),
                        const Expanded(
                          child: Text(
                            'Map View',
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                        ),
                        // Debug button to check coordinates
                        IconButton(
                          icon: const Icon(Icons.bug_report),
                          onPressed: () {
                            showDialog(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Coordinates Debug'),
                                content: SingleChildScrollView(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('Current Location:'),
                                      Text(
                                          'Raw: ${widget.from?.latitude}, ${widget.from?.longitude}'),
                                      Text(
                                          'Corrected: ${from?.latitude}, ${from?.longitude}'),
                                      const SizedBox(height: 12),
                                      const Text('Facility Location:'),
                                      Text(
                                          'Raw: ${widget.to?.latitude}, ${widget.to?.longitude}'),
                                      Text(
                                          'Corrected: ${to?.latitude}, ${to?.longitude}'),
                                      const SizedBox(height: 12),
                                      if (from != null && to != null) ...[
                                        const Text('Calculations:'),
                                        Text(
                                            'Haversine distance: ${_calculateDistance(from, to).toStringAsFixed(2)} km'),
                                        if (_routeDistanceMeters != null)
                                          Text(
                                              'Route distance: ${(_routeDistanceMeters! / 1000).toStringAsFixed(2)} km'),
                                      ],
                                      const SizedBox(height: 12),
                                      const Text(
                                          'Expected facility: 12.5875, 37.4413'),
                                      const Text(
                                          'Expected current: 9.0245, 38.7485'),
                                      const Text('Expected distance: ~421 km'),
                                    ],
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(ctx).pop(),
                                    child: const Text('OK'),
                                  ),
                                ],
                              ),
                            );
                          },
                          tooltip: 'Debug coordinates',
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: _isFullScreen
                          ? MediaQuery.of(context).size.height * 0.95
                          : isDirections
                              ? MediaQuery.of(context).size.height * 0.85
                              : MediaQuery.of(context).size.height * 0.35,
                      child: LayoutBuilder(
                        builder: (ctx, constraints) {
                          final dpr = MediaQuery.of(ctx).devicePixelRatio;

                          return Stack(
                            children: [
                              RepaintBoundary(
                                child: FlutterMap(
                                  mapController: _mapController,
                                  options: MapOptions(
                                    initialCenter: _mapCenter ??
                                        from ??
                                        (to ??
                                            LatLng(12.0,
                                                38.0)), // Center on Ethiopia
                                    initialZoom:
                                        _zoom.clamp(_minMapZoom, _maxMapZoom),
                                    minZoom: _minMapZoom,
                                    maxZoom: _maxMapZoom,
                                    onPositionChanged: (pos, hasGesture) {
                                      setState(() {
                                        _mapCenter = pos.center;
                                      });
                                                                          final z = pos.zoom
                                          .clamp(_minMapZoom, _maxMapZoom);
                                      setState(() => _zoom = z);
                                                                        },
                                    // Enable interactive features for better UX
                                    interactionOptions: InteractionOptions(
                                      flags: InteractiveFlag.all &
                                          ~InteractiveFlag.rotate,
                                      pinchZoomThreshold: 0.5,
                                    ),
                                  ),
                                  children: [
                                    // OpenStreetMap tile layer with upscaling provider.
                                    TileLayer(
                                      urlTemplate:
                                          'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
                                      subdomains: const ['a', 'b', 'c'],
                                      userAgentPackageName:
                                          'com.example.findmed',
                                      // Use standard 256 tiles.
                                      tileSize: 256,
                                      // OSM provides tiles up to zoom ~19
                                      maxNativeZoom: 19,
                                      // Enable retina mode on high-DPI screens
                                      retinaMode: dpr > 1.0,
                                      // Provide an error image for missing tiles
                                      errorImage: const NetworkImage(
                                          'https://via.placeholder.com/256/eee/ccc?text=Error'),
                                      // Use our custom provider for upscaling above native zoom
                                      tileProvider: UpscalingTileProvider(
                                          maxNativeZoom: 19),
                                    ),
                                    if (polylines.isNotEmpty)
                                      PolylineLayer(polylines: polylines),
                                    if (markers.isNotEmpty)
                                      MarkerLayer(markers: markers),
                                  ],
                                ),
                              ),
                              // Fullscreen toggle
                              Positioned(
                                right: 8,
                                top: 56,
                                child: IconButton(
                                  icon: Icon(_isFullScreen
                                      ? Icons.fullscreen_exit
                                      : Icons.fullscreen),
                                  color: Colors.black87,
                                  onPressed: () async {
                                    final entering = !_isFullScreen;
                                    if (entering) {
                                      await SystemChrome.setEnabledSystemUIMode(
                                          SystemUiMode.immersiveSticky);
                                    } else {
                                      await SystemChrome.setEnabledSystemUIMode(
                                          SystemUiMode.edgeToEdge);
                                    }
                                    setState(() => _isFullScreen = entering);
                                  },
                                  tooltip: _isFullScreen
                                      ? 'Exit full screen'
                                      : 'Full screen',
                                ),
                              ),
                              // Left info panel
                              if (_showLeftPanel && !_isFullScreen)
                                Positioned(
                                  left: 8,
                                  top: 120,
                                  bottom: 8,
                                  width: MediaQuery.of(context).size.width *
                                              0.38 <
                                          360
                                      ? MediaQuery.of(context).size.width * 0.38
                                      : 360,
                                  child: Card(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    elevation: 6,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: const BoxDecoration(
                                            borderRadius: BorderRadius.vertical(
                                                top: Radius.circular(12)),
                                            color: Color(0xFFEFF6FF),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    '${(from ?? _deviceLocation) != null ? (from ?? _deviceLocation)!.latitude.toStringAsFixed(6) : '-'} , ${(from ?? _deviceLocation) != null ? (from ?? _deviceLocation)!.longitude.toStringAsFixed(6) : '-'}',
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 6),
                                            ],
                                          ),
                                        ),
                                        const Divider(height: 1),
                                        Expanded(
                                          child: ListView(
                                            padding: const EdgeInsets.all(12),
                                            children: [
                                              const Text(
                                                'HCQR+2G4 Gondar',
                                                style: TextStyle(
                                                    fontWeight:
                                                        FontWeight.w600),
                                              ),
                                              const SizedBox(height: 8),
                                              const Text('Add a missing place'),
                                              const SizedBox(height: 8),
                                              const Text('Add your business'),
                                              const SizedBox(height: 8),
                                              const Text('Add a label'),
                                              const SizedBox(height: 16),
                                              ElevatedButton.icon(
                                                onPressed: () {},
                                                icon: const Icon(Icons.share),
                                                label: const Text('Share'),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              // Zoom controls with better UX
                              Positioned(
                                right: 8,
                                bottom: 8,
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.2),
                                        blurRadius: 8,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.add, size: 20),
                                        color: Colors.black87,
                                        onPressed: () {
                                          final newZoom = (_zoom + 1.0)
                                              .clamp(_minMapZoom, _maxMapZoom)
                                              .toDouble();
                                          final center = _mapCenter ??
                                              from ??
                                              to ??
                                              LatLng(12.0, 38.0);
                                          _mapController.move(center, newZoom);
                                        },
                                        tooltip: 'Zoom In',
                                      ),
                                      Container(
                                        width: 36,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 4),
                                        child: Text(
                                          _zoom.toStringAsFixed(1),
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        icon:
                                            const Icon(Icons.remove, size: 20),
                                        color: Colors.black87,
                                        onPressed: () {
                                          final newZoom = (_zoom - 1.0)
                                              .clamp(_minMapZoom, _maxMapZoom)
                                              .toDouble();
                                          final center = _mapCenter ??
                                              (from ??
                                                  to ??
                                                  LatLng(12.0, 38.0));
                                          _mapController.move(center, newZoom);
                                        },
                                        tooltip: 'Zoom Out',
                                      ),
                                      const SizedBox(height: 4),
                                      Divider(
                                        color: Colors.grey[300],
                                        height: 1,
                                        indent: 8,
                                        endIndent: 8,
                                      ),
                                      const SizedBox(height: 4),
                                      IconButton(
                                        icon: const Icon(Icons.my_location,
                                            size: 20),
                                        color: Colors.black87,
                                        onPressed: () async {
                                          await _ensureDeviceLocation();
                                          final effective = _correctedFrom;
                                          if (effective != null) {
                                            _mapController.move(
                                                effective, _zoom);
                                          }
                                        },
                                        tooltip: 'My Location (refresh)',
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Map loading indicator
                              if (_loadingRoute)
                                Positioned.fill(
                                  child: Container(
                                    color: const Color.fromRGBO(0, 0, 0, 0.3),
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                        valueColor:
                                            AlwaysStoppedAnimation<Color>(
                                                Colors.white),
                                      ),
                                    ),
                                  ),
                                ),

                              // If a facility is selected for directions, show a small overlay
                              if (_selectedFacility != null &&
                                  _showOnlySelected)
                                Positioned(
                                  right: 12,
                                  top: 12,
                                  child: Card(
                                    elevation: 4,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 8),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Text(
                                                    _selectedFacility?[
                                                            'name'] ??
                                                        'Selected',
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.bold)),
                                                const SizedBox(height: 4),
                                                Text(
                                                  _routeDistanceMeters != null
                                                      ? '${(_routeDistanceMeters! / 1000).toStringAsFixed(2)} km'
                                                      : 'Directions',
                                                  style: const TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.grey),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          TextButton(
                                            onPressed: () {
                                              setState(() {
                                                _selectedFacility = null;
                                                _showOnlySelected = false;
                                                _routePoints = [];
                                                _routeDistanceMeters = null;
                                                _routeDurationSec = null;
                                              });
                                            },
                                            child: const Text('Show all'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (!(isDirections || _isFullScreen))
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 4,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 8),
                        child: Row(
                          children: [
                            const Icon(Icons.zoom_out, size: 18),
                            Expanded(
                              child: Slider(
                                value: _zoom
                                    .clamp(_minMapZoom, _maxMapZoom)
                                    .toDouble(),
                                min: _minMapZoom,
                                max: _maxMapZoom,
                                divisions:
                                    ((_maxMapZoom - _minMapZoom) * 2).toInt(),
                                label: _zoom.toStringAsFixed(1),
                                onChanged: (v) {
                                  setState(() => _zoom = v);
                                  final center = _mapCenter ??
                                      from ??
                                      to ??
                                      LatLng(12.0, 38.0);
                                  _mapController.move(center, v);
                                },
                              ),
                            ),
                            const Icon(Icons.zoom_in, size: 18),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                '${_zoom.toStringAsFixed(1)}x',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_routePoints.isNotEmpty && !_loadingRoute)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.1),
                              blurRadius: 4,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.route,
                                  color: Colors.blue, size: 24),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _routeDistanceMeters != null
                                        ? '${(_routeDistanceMeters! / 1000).toStringAsFixed(2)} km'
                                        : 'Calculating distance...',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (_routeDurationSec != null)
                                    Text(
                                      'Approx. ${(_routeDurationSec! / 60).toStringAsFixed(0)} minutes',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.directions,
                                  color: Colors.blue),
                              onPressed: from != null && to != null
                                  ? () {
                                      final url =
                                          'https://www.google.com/maps/dir/?api=1&origin=${from.latitude},${from.longitude}&destination=${to.latitude},${to.longitude}&travelmode=driving';
                                      launchUrlString(url);
                                    }
                                  : null,
                              tooltip: 'Open in Google Maps',
                            ),
                            // Live tracking controls
                            const SizedBox(width: 8),
                            if (_routePoints.isNotEmpty)
                              Row(children: [
                                ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                      minimumSize: const Size(44, 36)),
                                  onPressed: _isTracking
                                      ? _stopLiveTracking
                                      : _startLiveTracking,
                                  icon: Icon(_isTracking
                                      ? Icons.stop
                                      : Icons.play_arrow),
                                  label: Text(_isTracking ? 'Stop' : 'Start'),
                                ),
                                const SizedBox(width: 8),
                                if (_remainingMeters != null)
                                  Text(
                                    '${(_remainingMeters! / 1000).toStringAsFixed(2)} km left',
                                    style: const TextStyle(
                                        fontSize: 12, color: Colors.grey),
                                  ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.clear,
                                      color: Colors.grey),
                                  onPressed: () {
                                    setState(() {
                                      _routePoints = [];
                                      _routeDistanceMeters = null;
                                      _routeDurationSec = null;
                                      _selectedFacility = null;
                                      _showOnlySelected = false;
                                    });
                                  },
                                  tooltip: 'Clear route',
                                ),
                              ]),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            bottomNavigationBar: isDirections
                ? BottomAppBar(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12.0, vertical: 8),
                      child: Row(
                        children: [
                          TextButton.icon(
                            onPressed: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                            },
                            icon: const Icon(Icons.arrow_back),
                            label: const Text('Back'),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              }
                            },
                            icon: const Icon(Icons.close),
                            label: const Text('Close'),
                          ),
                        ],
                      ),
                    ),
                  )
                : BottomAppBar(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12.0, vertical: 8),
                      child: Row(
                        children: [
                          TextButton.icon(
                            onPressed: () => _showMoreFacilities(_all),
                            icon: const Icon(Icons.more_horiz),
                            label: const Text('More facilities'),
                          ),
                          const Spacer(),
                          IconButton(
                            tooltip: 'Center on my location',
                            onPressed: _correctedFrom != null
                                ? () {
                                    final ef = _correctedFrom!;
                                    _mapController.move(ef, _zoom);
                                  }
                                : null,
                            icon: const Icon(Icons.my_location),
                          ),
                          IconButton(
                            tooltip: 'Open destination in Maps',
                            onPressed: to != null
                                ? () {
                                    final synthetic = {
                                      'location': {
                                        'coordinates': [
                                          to.longitude,
                                          to.latitude
                                        ]
                                      }
                                    };
                                    _openInMaps(synthetic);
                                  }
                                : null,
                            icon: const Icon(Icons.map),
                          ),
                        ],
                      ),
                    ),
                  ));
      },
    );
  }

  double haversine(double lat1, double lon1, double lat2, double lon2) {
    const R = 6371.0;
    double toRad(double x) => x * pi / 180.0;
    final dlat = toRad(lat2 - lat1);
    final dlon = toRad(lon2 - lon1);
    final a = pow(sin(dlat / 2), 2) +
        cos(toRad(lat1)) * cos(toRad(lat2)) * pow(sin(dlon / 2), 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }
}
