import 'package:flutter/material.dart';
import 'services/theme_service.dart';
import 'services/app_config.dart';

import 'pages/home.dart';
import 'pages/map.dart';
import 'pages/favorites.dart';
import 'pages/notifications.dart';
import 'pages/login.dart';
import 'pages/register.dart';
import 'pages/reset_password.dart';
import 'pages/emergency.dart';
import '../widgets/app_drawer.dart';
import 'package:latlong2/latlong.dart';
import 'services/map_nav.dart';
import 'services/notification_center.dart';
import 'services/notifications.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'dart:convert';
import 'services/connectivity_service.dart';
import 'package:app_settings/app_settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ThemeService.instance.init();
  // Load persisted app configuration (e.g. backend host/IP) so APIs can use it.
  await AppConfig.instance.init();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeService.instance.isDark,
      builder: (context, isDark, child) {
        return MaterialApp(
          title: 'FindMed Mobile',
          theme: ThemeData(
              primarySwatch: Colors.blue,
              brightness: Brightness.light,
              textButtonTheme: TextButtonThemeData(
                style: TextButton.styleFrom(foregroundColor: Colors.blue),
              ),
              elevatedButtonTheme: ElevatedButtonThemeData(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.blue),
              )),
          darkTheme: ThemeData(
            brightness: Brightness.dark,
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(foregroundColor: Colors.blue[200]),
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style:
                  ElevatedButton.styleFrom(backgroundColor: Colors.blue[300]),
            ),
          ),
          themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
          home: const AppShell(),
          routes: {
            '/login': (_) => const LoginPage(),
            '/register': (_) => const RegisterPage(),
            '/reset': (_) => const ResetPasswordPage(),
          },
        );
      },
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;
  int _bodyIndex = 0;
  bool _menuVisible = true;

  LatLng? _mapFrom;
  LatLng? _mapTo;

  bool _offlineDialogShown = false;

  @override
  void initState() {
    super.initState();
    // initialize notification center and setup socket for real-time notifications
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final platform = Theme.of(context).platform;
      await NotificationCenter.refresh();
      try {
        final configured = AppConfig.instance.host.value;
        final base = (configured != null && configured.isNotEmpty)
            ? (configured.startsWith('http')
                ? configured
                : 'http://$configured')
            : (platform == TargetPlatform.android
                ? 'http://10.0.2.2:5000'
                : 'http://127.0.0.1:5000');
        final url = base;
        final socket = io.io(url, <String, dynamic>{
          'transports': ['websocket']
        });
        socket.on('connect', (_) {});
        socket.on('notification', (data) {
          try {
            Map<String, dynamic> m;
            if (data is Map) {
              m = Map<String, dynamic>.from(data);
            } else {
              m = jsonDecode(data.toString()) as Map<String, dynamic>;
            }
            NotificationCenter.addNotification(m);
          } catch (_) {}
        });
        socket.on('notification_reminder', (data) {
          try {
            Map<String, dynamic> m;
            if (data is Map) {
              m = Map<String, dynamic>.from(data);
            } else {
              m = jsonDecode(data.toString()) as Map<String, dynamic>;
            }
            NotificationCenter.addNotification(m);
            try {
              NotificationCenter.refresh();
            } catch (_) {}
          } catch (_) {}
        });
        socket.on('notification_deleted', (data) {
          // refresh notification list and counts
          try {
            NotificationCenter.refresh();
          } catch (_) {}
        });
        socket.on('notification_updated', (data) {
          try {
            NotificationCenter.refresh();
          } catch (_) {}
        });
      } catch (_) {}
    });
    MapNav.instance.target.addListener(() {
      final t = MapNav.instance.target.value;
      if (t != null) {
        setState(() {
          _mapFrom = t['from'];
          _mapTo = t['to'];
          _currentIndex = 1;
          _bodyIndex = 1;
        });
        MapNav.instance.clear();
      }
    });

    // Listen for connectivity changes and show a persistent dialog when offline
    ConnectivityService.instance.onStatusChange.listen((online) {
      if (!mounted) return;
      if (!online) {
        _showOfflineDialog();
      } else {
        _hideOfflineDialog();
      }
    });
  }

  List<Widget> get _pages => [
        const HomePage(),
        MapPage(from: _mapFrom, to: _mapTo),
        const FavoritesPage(),
        const NotificationsPage(),
        const EmergencyPage(),
      ];

  List<BottomNavigationBarItem> _navItems(BuildContext ctx) => [
        const BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Home'),
        const BottomNavigationBarItem(icon: Icon(Icons.map), label: 'Map'),
        const BottomNavigationBarItem(
            icon: Icon(Icons.favorite), label: 'Favorites'),
        BottomNavigationBarItem(
            icon: ValueListenableBuilder<int>(
              valueListenable: NotificationCenter.unreadCount,
              builder: (context, count, child) {
                if (count <= 0) return const Icon(Icons.notifications);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.notifications),
                    Positioned(
                      right: -6,
                      top: -6,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        constraints:
                            const BoxConstraints(minWidth: 20, minHeight: 20),
                        child: Center(
                            child: Text(
                          count > 99 ? '99+' : count.toString(),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 11),
                        )),
                      ),
                    )
                  ],
                );
              },
            ),
            label: 'Notifications'),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FindMed'),
        leading: Builder(
          builder: (ctx) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(ctx).openDrawer(),
          ),
        ),
      ),
      drawer: AppDrawer(onSelectTab: (i) {
        if (i == 99) {
          // show Emergency inside the main body (keeps bottom nav visible)
          setState(() => _bodyIndex = 4);
        } else {
          setState(() {
            _currentIndex = i;
            _bodyIndex = i;
          });
        }
      }),
      body: Column(
        children: [
          ValueListenableBuilder<Map<String, dynamic>?>(
            valueListenable: NotificationCenter.latest,
            builder: (ctx, latest, child) {
              if (latest == null) return const SizedBox.shrink();
              final title = latest['title']?.toString() ?? '';
              final body = latest['body']?.toString() ?? '';
              return Material(
                color: Colors.yellow[100],
                child: ListTile(
                  leading: const Icon(Icons.notifications),
                  title: Text(title),
                  subtitle:
                      Text(body, maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        child: const Text('View'),
                        onPressed: () async {
                          // mark latest as read (if possible) and navigate to notifications
                          try {
                            final id = latest['id']?.toString();
                            if (id != null && id.isNotEmpty) {
                              await NotificationsService.markRead(id);
                              NotificationCenter.markReadLocally(id);
                            }
                          } catch (_) {}
                          setState(() {
                            _currentIndex = 3;
                            _bodyIndex = 3;
                          });
                          NotificationCenter.clearLatest();
                        },
                      ),
                      const SizedBox(width: 8),
                      TextButton(
                        child: const Text('Close'),
                        onPressed: () {
                          NotificationCenter.clearLatest();
                        },
                      )
                    ],
                  ),
                ),
              );
            },
          ),
          Expanded(child: IndexedStack(index: _bodyIndex, children: _pages)),
        ],
      ),
      bottomNavigationBar: SizedBox(
        height: 88,
        child: Stack(
          alignment: Alignment.bottomCenter,
          children: [
            // Sliding bottom navigation
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              transform:
                  Matrix4.translationValues(0, _menuVisible ? 0 : 120, 0),
              child: Material(
                elevation: 12,
                color: Theme.of(context).colorScheme.surface,
                child: BottomNavigationBar(
                  currentIndex: _currentIndex,
                  items: _navItems(context),
                  onTap: (i) => setState(() {
                    _currentIndex = i;
                    _bodyIndex = i;
                  }),
                  type: BottomNavigationBarType.fixed,
                ),
              ),
            ),

            // Animated circular toggle that moves above/below the menu
            AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeInOut,
              bottom: _menuVisible ? 56 : 12,
              left: 0,
              right: 0,
              child: GestureDetector(
                onTap: () => setState(() => _menuVisible = !_menuVisible),
                child: Semantics(
                  button: true,
                  label: _menuVisible ? 'Hide menu' : 'Show menu',
                  child: Center(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOut,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                              color: Color.fromRGBO(0, 0, 0, 0.12),
                              blurRadius: 8),
                        ],
                      ),
                      child: AnimatedRotation(
                        turns: _menuVisible ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeInOut,
                        child: Icon(
                          Icons.keyboard_arrow_up,
                          size: 28,
                          color: Theme.of(context).colorScheme.secondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showOfflineDialog() {
    if (_offlineDialogShown) return;
    _offlineDialogShown = true;
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          title: Row(children: [
            Icon(Icons.signal_wifi_off,
                color: Theme.of(context).colorScheme.error),
            const SizedBox(width: 8),
            const Text('No Internet')
          ]),
          content: const Text(
              'Connection lost. Please check your internet connection or turn on Wi‑Fi / Mobile data.'),
          actions: [
            TextButton(
              onPressed: () async {
                final ok = await ConnectivityService.instance.checkConnection();
                if (ok) {
                  _hideOfflineDialog();
                } else {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Still offline')));
                  }
                }
              },
              child: const Text('Retry'),
            ),
            TextButton(
              onPressed: () {
                try {
                  // opens wifi settings on device (no-op on web)
                  AppSettings.openAppSettings();
                } catch (_) {}
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      ),
    ).then((_) {
      // dialog dismissed
      _offlineDialogShown = false;
    });
  }

  void _hideOfflineDialog() {
    if (!_offlineDialogShown) return;
    try {
      Navigator.of(context, rootNavigator: true).pop();
    } catch (_) {}
    _offlineDialogShown = false;
  }
}
