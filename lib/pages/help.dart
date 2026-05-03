import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../tailwind.dart';

class HelpPage extends StatefulWidget {
  const HelpPage({super.key});

  @override
  State<HelpPage> createState() => _HelpPageState();
}

class _HelpPageState extends State<HelpPage> {
  // User-focused FAQ entries
  final List<Map<String, String>> _faqs = [
    {
      'q': 'How do I search for a facility?',
      'a':
          'Open Home/Map, use the search box to enter a name or service, or use the map controls to pan and zoom. Tap a result to see details.'
    },
    {
      'q': 'How do I register a new user?',
      'a':
          'Open the drawer → Register. Fill name, email, phone and password then submit. Verify email if prompted.'
    },
    {
      'q': 'How do I log in?',
      'a':
          'Open drawer → Login, enter email and password and press Login. Once logged in you can save favorites and submit feedback.'
    },
    {
      'q': 'How to reset my password?',
      'a':
          'On the Login screen tap "Forgot password" and follow the steps (email or OTP via Telegram if enabled).'
    },
    {
      'q': 'How do I connect to the Telegram bot?',
      'a':
          'Open Profile → Connect Telegram and follow on-screen instructions to open the FindMed bot and confirm the link.'
    },
    {
      'q': 'How do I register as an agent (facility)?',
      'a':
          'Open Agent from the drawer → New Agent, fill facility details and optionally set a username/password for agent access.'
    },
    {
      'q': 'How do agents log in and update facility info?',
      'a':
          'Agents use the Agent page to log in with their username/password. After login use the Edit actions to update facility details.'
    },
    {
      'q': 'How to use the map and filters?',
      'a':
          'Use the Map tab to view nearby facilities. Use filter controls to restrict by type (hospital/pharmacy), services, ownership and distance.'
    },
    {
      'q': 'How do I send feedback or report an issue?',
      'a':
          'Open Send Feedback from the drawer, enter your message and optional attachments, and submit. Support will reply via email or Telegram if linked.'
    },
    {
      'q': 'How do I save favorites and rate facilities?',
      'a':
          'Tap the star icon on a facility to add to Favorites. Open Favorites to rate a facility using the Rate button.'
    },
    {
      'q': 'What is the emergency (SOS) button?',
      'a':
          'Open Emergency from the drawer and press SOS/Panic to share your location with emergency contacts configured in the app.'
    },
    {
      'q': 'How do I customize settings?',
      'a':
          'Open Settings from the drawer to change App theme, map provider, notification preferences, and backend host override.'
    },
  ];

  Future<void> _launchUrl(String url) async {
    final uri = Uri.parse(url);
    try {
      if (!await launchUrl(uri)) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Could not open link')));
      }
    } catch (_) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Could not open link')));
    }
  }

  // Return widgets for filtered & prioritized help sections
  List<Widget> _buildFilteredHelpSections() {
    final q = _query.trim();
    final filtered = _helpSections
        .where((s) => _matchesQuery(
            q, s['title'] as String, List<String>.from(s['content'])))
        .toList();

    // sort so higher score (title match) appears first when searching
    if (q.isNotEmpty) {
      filtered.sort((a, b) {
        final aScore = _matchScore(
            q, a['title'] as String, List<String>.from(a['content']));
        final bScore = _matchScore(
            q, b['title'] as String, List<String>.from(b['content']));
        return bScore.compareTo(aScore);
      });
    }

    if (filtered.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Center(
              child: Text('No matching help topics found.',
                  style: TextStyle(color: Colors.grey[700]))),
        )
      ];
    }

    return filtered.map((s) {
      final title = s['title'] as String;
      final content = List<String>.from(s['content']);
      final score = _matchScore(q, title, content);
      return ExpansionTile(
        title: Text(title),
        initiallyExpanded: q.isNotEmpty ? score > 0 : false,
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: content
                  .map((p) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Text(p),
                      ))
                  .toList(),
            ),
          )
        ],
      );
    }).toList();
  }

  Future<void> _emailSupport() async {
    final subject = Uri.encodeComponent('FindMed Support');
    final body = Uri.encodeComponent('Describe your issue or question here...');
    final mailto = 'mailto:support@findmed.example?subject=$subject&body=$body';
    await _launchUrl(mailto);
  }

  Future<void> _callSupport() async {
    const tel = 'tel:+251900000000';
    await _launchUrl(tel);
  }

  Future<void> _openTelegram() async {
    // open Telegram bot link; users may enter @FindMedBot in Telegram
    const tg = 'https://t.me/FindMedBot';
    await _launchUrl(tg);
  }

  final TextEditingController _searchController = TextEditingController();
  String _query = '';
  bool _searching = false;

  // Structured help sections used to build the UI and allow filtering
  final List<Map<String, dynamic>> _helpSections = [
    {
      'title': 'Search for facilities',
      'content': [
        '1) Open the Home or Map tab.',
        '2) Use the search box to enter a facility name, service, or address.',
        '3) Use filters (type, ownership, distance) to narrow results.',
        '4) Tap a list item or map marker to view details and actions (call, navigate, save).',
      ],
    },
    {
      'title': 'Register a new user',
      'content': [
        '1) Open the drawer and tap Register.',
        '2) Fill your full name, email, phone and a secure password.',
        '3) Submit the form; verify your email or OTP if prompted.',
        '4) After verification you can log in and save favorites.',
      ],
    },
    {
      'title': 'Login & Password Reset',
      'content': [
        'Login: Open drawer → Login and enter your credentials.',
        'Password reset: On the Login screen tap Forgot password and follow instructions to receive a reset link or OTP.',
      ],
    },
    {
      'title': 'Connect to Telegram bot',
      'content': [
        '1) Open Profile → Connect Telegram.',
        '2) Follow the on-screen steps to open the FindMed bot in Telegram and confirm the link.',
        '3) Once linked, you can receive OTPs and notifications via Telegram.',
      ],
    },
    {
      'title': 'Register / Login as an Agent (facility)',
      'content': [
        'Register agent: Open Agent in the drawer → New Agent. Fill facility name, type and contact details.',
        'Optionally set a username and password to manage the facility.',
        'Agent login & update: Use the Agent page to log in with your credentials and update facility details from the admin area in-app.',
      ],
    },
    {
      'title': 'Map usage & Filters',
      'content': [
        'Pan and zoom the map to explore nearby facilities.',
        'Use filter controls to select facility type, services, ownership, and search radius.',
        'Tap a marker to open quick actions like call, directions, save to favorites.',
      ],
    },
    {
      'title': 'Feedback & Reporting issues',
      'content': [
        'Open Send Feedback from the drawer, enter your message, attach screenshots if needed, and submit.',
        'Support will respond via email or Telegram if you linked it.',
      ],
    },
    {
      'title': 'Favorites and Ratings',
      'content': [
        'Tap the star icon on a facility to save it to Favorites.',
        'Open Favorites from the drawer to see saved items.',
        'Use the Rate button on a favorite to submit a rating; ratings help other users find trusted facilities.',
      ],
    },
    {
      'title': 'Emergency / SOS',
      'content': [
        'Open Emergency from the drawer and press SOS / Panic.',
        'The app will ask to share your location with emergency contacts and provide quick call/navigation actions to nearby hospitals.',
      ],
    },
    {
      'title': 'Settings & Customization',
      'content': [
        'Open Settings from the drawer to change theme (light/dark), map provider, and notification preferences.',
        'Use the Backend Host setting only if you need to override the default server address (advanced).',
      ],
    },
  ];

  bool _matchesQuery(String query, String title, List<String> content) {
    if (query.trim().isEmpty) return true;
    final q = query.toLowerCase();
    if (title.toLowerCase().contains(q)) return true;
    for (final p in content) {
      if (p.toLowerCase().contains(q)) return true;
    }
    return false;
  }

  // Score match relevance: 2 = title match, 1 = content match, 0 = none
  int _matchScore(String query, String title, List<String> content) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return 0;
    if (title.toLowerCase().contains(q)) return 2;
    for (final p in content) {
      if (p.toLowerCase().contains(q)) return 1;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search help...',
                  border: InputBorder.none,
                ),
                onChanged: (v) => setState(() => _query = v),
              )
            : const Text('Help'),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                if (_searching) {
                  _searchController.clear();
                  _query = '';
                }
                _searching = !_searching;
              });
            },
          )
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),

            // Search hint when not using the AppBar search
            if (!_searching)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _query.isEmpty
                            ? 'Tap the search icon to quickly find help topics and FAQs.'
                            : 'Showing results for "$_query"',
                        style: TextStyle(color: Colors.grey[700]),
                      ),
                    ),
                  ],
                ),
              ),

            // The help content area is independently scrollable so contact/footer stay visible
            Expanded(
              child: ListView(
                children: [
                  // Build help sections from structured list and filter them by query
                  ..._buildFilteredHelpSections(),

                  // Additional detailed sections (kept minimal here, filter by query)
                  if (_query.trim().isEmpty ||
                      'setup run backend run admin run mobile publish workflow favorites admin reports troubleshooting'
                          .contains(_query.toLowerCase())) ...[
                    ExpansionTile(
                      title: const Text('Setup & Prerequisites'),
                      initiallyExpanded:
                          _matchesQuery(_query, 'Setup & Prerequisites', [
                        'Prerequisites:',
                        '- Node.js (16+), npm',
                        '- MongoDB (if using DB)',
                        '- Flutter SDK for mobile'
                      ]),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              Text('Prerequisites:'),
                              SizedBox(height: 6),
                              Text('- Node.js (16+), npm',
                                  style: TextStyle(fontFamily: 'monospace')),
                              Text('- MongoDB (if using DB)',
                                  style: TextStyle(fontFamily: 'monospace')),
                              Text('- Flutter SDK for mobile',
                                  style: TextStyle(fontFamily: 'monospace')),
                            ],
                          ),
                        )
                      ],
                    ),
                    ExpansionTile(
                      title: const Text('Run Backend (step-by-step)'),
                      initiallyExpanded:
                          _matchesQuery(_query, 'Run Backend (step-by-step)', [
                        '1) Install dependencies',
                        'cd backend\\nnpm install',
                        '2) Start server',
                        'npm start'
                      ]),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('1) Install dependencies'),
                              const SizedBox(height: 6),
                              const SelectableText('cd backend\\nnpm install',
                                  style: TextStyle(fontFamily: 'monospace')),
                              const SizedBox(height: 12),
                              const Text('2) Start server'),
                              const SizedBox(height: 6),
                              const SelectableText('npm start',
                                  style: TextStyle(fontFamily: 'monospace')),
                              const SizedBox(height: 12),
                              const Text('Notes:'),
                              const SizedBox(height: 6),
                              const Text(
                                  '- Backend runs on port 5000 by default.'),
                              const Text(
                                  '- Android emulator should use 10.0.2.2 to reach host.'),
                            ],
                          ),
                        )
                      ],
                    ),
                    ExpansionTile(
                      title: const Text('Run Admin UI (step-by-step)'),
                      initiallyExpanded: _matchesQuery(
                          _query, 'Run Admin UI (step-by-step)', [
                        'cd frontend/admin\\nnpm install\\nnpm run dev',
                        'http://localhost:3000'
                      ]),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              SelectableText(
                                  'cd frontend/admin\\nnpm install\\nnpm run dev',
                                  style: TextStyle(fontFamily: 'monospace')),
                              SizedBox(height: 8),
                              Text(
                                  'The admin UI is usually available at http://localhost:3000'),
                            ],
                          ),
                        )
                      ],
                    ),
                    ExpansionTile(
                      title: const Text('Run Mobile (Flutter)'),
                      initiallyExpanded: _matchesQuery(
                          _query, 'Run Mobile (Flutter)', [
                        'cd mobile\\nflutter pub get\\nflutter run',
                        'AppConfig host'
                      ]),
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: const [
                              SelectableText(
                                  'cd mobile\\nflutter pub get\\nflutter run',
                                  style: TextStyle(fontFamily: 'monospace')),
                              SizedBox(height: 8),
                              Text(
                                  '- Use AppConfig host override to set backend host.'),
                              Text('- Android emulator: use 10.0.2.2:5000'),
                            ],
                          ),
                        )
                      ],
                    ),
                  ],

                  // FAQs header
                  const SizedBox(height: 12),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('Frequently Asked Questions',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w600)),
                  ),

                  // Filtered FAQ list
                  ..._faqs.where((f) {
                    final q = _query.trim().toLowerCase();
                    if (q.isEmpty) return true;
                    return (f['q']!.toLowerCase().contains(q) ||
                        f['a']!.toLowerCase().contains(q));
                  }).map((f) => ListTile(
                        title: Text(f['q']!),
                        subtitle: Text(f['a']!),
                      )),

                  const SizedBox(height: 12),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Contact actions remain fixed below the scroll area
            const Text('Contact Support',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text(
                'If you need more help, contact our support team via email, phone or Telegram.'),
            const SizedBox(height: 12),

            Row(children: [
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.email),
                  label: const Text('Email Support'),
                  onPressed: _emailSupport,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.phone),
                  label: const Text('Call Support'),
                  onPressed: _callSupport,
                ),
              ),
            ]),

            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _openTelegram,
              icon: const Icon(Icons.send),
              label: const Text('Open Telegram Bot'),
            ),

            const SizedBox(height: 20),
            Center(
                child: Text('FindMed — version 0.0.1',
                    style: TextStyle(color: Colors.grey[600]))),
          ],
        ),
      ),
    );
  }
}
