import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth.dart';
import '../services/notifications.dart';
import '../pages/login.dart';
import '../pages/register.dart';
import '../pages/profile.dart';
import '../pages/medical_profile.dart';
import '../pages/settings.dart';
import '../pages/agent.dart';
import '../pages/help.dart';
import '../pages/feedback.dart';
import '../pages/about.dart';
import '../pages/chat.dart';
import '../pages/booking_page.dart';
import '../pages/community.dart';
import '../pages/history_page.dart';
import '../pages/legal.dart';
import '../pages/notifications.dart';
import '../pages/reports.dart';
import '../pages/saved_facilities.dart';
import '../pages/secondary.dart';

class AppDrawer extends StatefulWidget {
  final void Function(int)? onSelectTab;
  const AppDrawer({super.key, this.onSelectTab});

  @override
  State<AppDrawer> createState() => _AppDrawerState();
}

class _AppDrawerState extends State<AppDrawer> {
  final AuthService _auth = AuthService.instance;
  bool _hasAgent = false;
  String? _agentFacilityType;
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _auth.init().then((_) => setState(() {}));
    _auth.addListener(_onAuth);
    SharedPreferences.getInstance().then((prefs) {
      final aid = prefs.getString('agentId');
      final ftype = prefs.getString('agentFacilityType');
      if (aid != null && aid.isNotEmpty) setState(() => _hasAgent = true);
      if (ftype != null && ftype.isNotEmpty) {
        setState(() => _agentFacilityType = ftype);
      }
      _loadUnreadCount();
    });
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    super.dispose();
  }

  void _onAuth() {
    setState(() {});
    _loadUnreadCount();
  }

  Future<void> _loadUnreadCount() async {
    try {
      final user = _auth.user;
      List<Map<String, dynamic>> list = [];
      if (user != null && (user['email'] ?? '').toString().isNotEmpty) {
        list = await NotificationsService.list(email: user['email'].toString());
      } else {
        final fid = await NotificationsService.lastFeedbackId();
        if (fid != null) {
          list = await NotificationsService.list(feedbackId: fid);
        }
      }
      final unread = list.where((n) => n['read'] != true).length;
      if (mounted) setState(() => _unread = unread);
    } catch (e) {
      // ignore errors
    }
  }

  @override
  Widget build(BuildContext context) {
    final logged = _auth.isLoggedIn;
    final user = _auth.user;

    String initialLetter(String? name) {
      final s = (name ?? '').toString();
      return s.isNotEmpty ? s[0].toUpperCase() : 'U';
    }

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: Theme.of(context).primaryColor,
              padding: const EdgeInsets.all(16),
              child: logged && user != null
                  ? Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: Colors.white,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Text(initialLetter(user['fullName'] ??
                                  user['name'] ??
                                  user['email'])),
                              if (_unread > 0)
                                Positioned(
                                  right: -6,
                                  top: -6,
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle),
                                    constraints: const BoxConstraints(
                                        minWidth: 18, minHeight: 18),
                                    child: Center(
                                      child: Text(
                                        _unread > 99 ? '99+' : '$_unread',
                                        style: const TextStyle(
                                            color: Colors.white, fontSize: 10),
                                      ),
                                    ),
                                  ),
                                )
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text(
                                    user['fullName'] ??
                                        user['name'] ??
                                        user['email'] ??
                                        'User',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (_hasAgent) ...[
                                  const SizedBox(width: 8),
                                  Icon(
                                    (_agentFacilityType == 'pharmacy')
                                        ? Icons.local_pharmacy
                                        : Icons.medical_services,
                                    color: Colors.white,
                                    size: 18,
                                  )
                                ]
                              ]),
                              const SizedBox(height: 6),
                              Text(
                                'ID: ${user['id'] ?? user['_id'] ?? '-'}',
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await _auth.logout();
                            Navigator.of(context).pop(); // Close drawer
                            Navigator.of(context).pushAndRemoveUntil(
                              MaterialPageRoute(
                                  builder: (_) => const LoginPage()),
                              (route) => false,
                            );
                          },
                          child: const Text('Logout',
                              style: TextStyle(color: Colors.white)),
                        )
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Welcome',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            ElevatedButton(
                              onPressed: () {
                                Navigator.pop(context);
                                Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => const LoginPage()));
                              },
                              child: const Text('Login'),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white),
                              onPressed: () {
                                Navigator.pop(context);
                                Navigator.of(context).push(MaterialPageRoute(
                                    builder: (_) => const RegisterPage()));
                              },
                              child: const Text('Register'),
                            )
                          ],
                        ),
                        if (_hasAgent) ...[
                          const SizedBox(height: 8),
                          const Text('Agent ID registered on this device',
                              style: TextStyle(
                                  color: Color.fromARGB(179, 194, 9, 9),
                                  fontSize: 12))
                        ]
                      ],
                    ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  if (logged) ...[
                    ListTile(
                      leading: const Icon(Icons.person),
                      title: const Text('Profile Management'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const ProfilePage()));
                      },
                    ),
                    ListTile(
                      leading: const Icon(Icons.medical_services),
                      title: const Text('Medical Profile'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const MedicalProfilePage()));
                      },
                    ),
                  ],
                  ListTile(
                    leading: const Icon(Icons.map),
                    title: const Text('Home / Map'),
                    onTap: () {
                      Navigator.pop(context);
                      widget.onSelectTab?.call(0);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.favorite),
                    title: const Text('Favorites'),
                    onTap: () {
                      Navigator.pop(context);
                      widget.onSelectTab?.call(2);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.warning),
                    title: const Text('Emergency'),
                    onTap: () {
                      Navigator.pop(context);
                      widget.onSelectTab?.call(99);
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.settings),
                    title: const Text('Settings'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const SettingsPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.person_search),
                    title: const Text('Agent'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AgentPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.help),
                    title: const Text('Help & FAQ'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const HelpPage()));
                    },
                  ),
                  if (logged)
                    ListTile(
                      leading: const Icon(Icons.chat),
                      title: const Text('Support Chat'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const ChatPage()));
                      },
                    ),
                  ListTile(
                    leading: const Icon(Icons.feedback),
                    title: const Text('Send Feedback'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => const FeedbackPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.info),
                    title: const Text('About'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const AboutPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: const Text('Bookings'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const BookingPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.people),
                    title: const Text('Community'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const CommunityPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('History'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const HistoryPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.notifications),
                    title: const Text('Notifications'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const NotificationsPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.bookmark),
                    title: const Text('Saved Facilities'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const SavedFacilitiesPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.assessment),
                    title: const Text('Reports'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const ReportsPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.gavel),
                    title: const Text('Legal'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const LegalPage()));
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.more_horiz),
                    title: const Text('Secondary'),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const SecondaryFeaturesPage()));
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
