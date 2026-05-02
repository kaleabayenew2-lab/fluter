import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth.dart';
import '../services/theme_service.dart';
import '../services/admin_api.dart';
import '../services/app_config.dart';
import 'profile.dart';
import 'medical_profile.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final AuthService _auth = AuthService.instance;
  bool _notifications = true;
  bool _darkTheme = false;
  bool _analytics = false; // local analytics toggle
  bool _loadingServer = false;
  Map<String, dynamic> _serverSettings = {};

  @override
  void initState() {
    super.initState();
    _loadPrefs();
    _auth.init().then((_) => setState(() {}));
    _auth.addListener(_onAuth);
    // load server settings on enter
    _syncSettings();

    // sync local `_darkTheme` with ThemeService and listen for changes
    _darkTheme = ThemeService.instance.isDark.value;
    ThemeService.instance.isDark.addListener(() {
      if (mounted) {
        setState(() => _darkTheme = ThemeService.instance.isDark.value);
      }
    });
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    super.dispose();
  }

  void _onAuth() => setState(() {});

  Future<void> _loadPrefs() async {
    final sp = await SharedPreferences.getInstance();
    setState(() {
      _notifications = sp.getBool('notifications') ?? true;
      _darkTheme = sp.getBool('darkTheme') ?? false;
      _analytics = sp.getBool('analytics') ?? false;
    });
  }

  Future<void> _setBool(String key, bool value) async {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    final logged = _auth.isLoggedIn;
    final user = _auth.user;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          const SizedBox(height: 6),
          const Text('Account',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.person),
              title: Text(logged
                  ? (user?['fullName'] ?? 'My Account')
                  : 'Not signed in'),
              subtitle: logged ? Text(user?['email'] ?? '') : null,
              trailing: logged
                  ? TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor:
                              Theme.of(context).colorScheme.primary),
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const ProfilePage()));
                      },
                      child: const Text('Manage'),
                    )
                  : TextButton(
                      style: TextButton.styleFrom(
                          foregroundColor:
                              Theme.of(context).colorScheme.primary),
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => const ProfilePage()));
                      },
                      child: const Text('Sign in'),
                    ),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Preferences',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          SwitchListTile(
            title: const Text('Enable notifications'),
            value: _notifications,
            onChanged: (v) {
              setState(() => _notifications = v);
              _setBool('notifications', v);
            },
            secondary: const Icon(Icons.notifications),
          ),
          SwitchListTile(
            title: const Text('Dark theme (app-level)'),
            value: _darkTheme,
            onChanged: (v) async {
              await ThemeService.instance.setDark(v);
              if (mounted) setState(() => _darkTheme = v);
            },
            secondary: const Icon(Icons.brightness_6),
          ),
          const SizedBox(height: 12),
          const Text('Medical',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.medical_services),
              title: const Text('Edit medical profile'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const MedicalProfilePage())),
            ),
          ),
          const SizedBox(height: 12),
          const Text('Data',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.upload_file),
                  title: const Text('Export data'),
                  subtitle: const Text(
                      'Generate a backup of saved facilities and profile'),
                  onTap: _exportData,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.delete_outline),
                  title: const Text('Clear local cache'),
                  subtitle:
                      const Text('Removes local-only stored data (not server)'),
                  onTap: _clearCache,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text('System',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cloud),
                  title: const Text('Server settings'),
                  subtitle: Text(_serverStatusSubtitle()),
                  trailing: _loadingServer
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2))
                      : TextButton(
                          style: TextButton.styleFrom(
                              foregroundColor:
                                  Theme.of(context).colorScheme.primary),
                          onPressed: _syncSettings,
                          child: const Text('Sync')),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.build),
                  title: const Text('Maintenance mode'),
                  subtitle: Text(_serverSettings['maintenanceMode'] == true
                      ? 'On'
                      : 'Off'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.map),
                  title: const Text('Map provider'),
                  subtitle: Text(
                      _serverSettings['mapProvider']?.toString() ?? 'Not set'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.link),
                  title: const Text('Backend host / IP'),
                  subtitle: ValueListenableBuilder<String?>(
                    valueListenable: AppConfig.instance.host,
                    builder: (_, value, __) {
                      return Text(value?.isNotEmpty == true
                          ? value!
                          : 'Using default (emulator / localhost)');
                    },
                  ),
                  trailing: TextButton(
                    style: TextButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.primary),
                    onPressed: _editBackendHost,
                    child: const Text('Edit'),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.backup),
                  title: const Text('Backup interval'),
                  subtitle: Text(
                      '${_serverSettings['backupIntervalDays'] ?? 'Not configured'} days'),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Enable analytics'),
                  value: _analytics,
                  onChanged: (v) {
                    setState(() => _analytics = v);
                    _setBool('analytics', v);
                  },
                  secondary: const Icon(Icons.analytics),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Text('Support',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('About this app'),
                  onTap: _showAbout,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.feedback_outlined),
                  title: const Text('Send feedback'),
                  onTap: _sendFeedback,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.bug_report),
                  title: const Text('Send logs / report issue'),
                  subtitle:
                      const Text('Attach debug logs to help troubleshooting'),
                  onTap: _sendLogs,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  void _showAbout() {
    showAboutDialog(
      context: context,
      applicationName: 'FindMed',
      applicationVersion: '1.0.0',
      children: const [Text('Mobile app for finding medical facilities.')],
    );
  }

  void _sendFeedback() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Send feedback'),
        content: const Text('You can send feedback via the website or email.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
  }

  Future<void> _syncSettings() async {
    setState(() => _loadingServer = true);
    try {
      final s = await AdminApi.getSettings();
      if (mounted) {
        setState(() => _serverSettings = s);
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Server settings synced')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to fetch server settings: $e')));
    } finally {
      if (mounted) setState(() => _loadingServer = false);
    }
  }

  String _serverStatusSubtitle() {
    if (_serverSettings.isEmpty) return 'Unknown (tap Sync)';
    final name = _serverSettings['appName'] ?? 'FindMed';
    final ver = _serverSettings['version'] ?? '';
    return '$name${ver != '' ? ' • v$ver' : ''}';
  }

  void _sendLogs() {
    // Placeholder: collect logs and send — implement a real endpoint later
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Send logs'),
        content: const Text(
            'This will attach debug logs and open an email composer (placeholder).'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Logs sent (placeholder)')));
              },
              child: const Text('Send')),
        ],
      ),
    );
  }

  void _editBackendHost() {
    final controller =
        TextEditingController(text: AppConfig.instance.host.value ?? '');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Backend host / IP'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'Enter the backend host or full URL so the app connects to your machine from other devices.'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Host or host:port (e.g. 192.168.43.1:5000)',
                hintText: '192.168.1.100:5000 or http://192.168.1.100:5000',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () async {
                // Clear and use default behavior (emulator/localhost)
                await AppConfig.instance.setHost(null);
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Backend host cleared (using default)')));
                }
              },
              child: const Text('Use default')),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () async {
                final v = controller.text.trim();
                if (v.isEmpty) return;
                await AppConfig.instance.setHost(v);
                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Backend host saved')));
                }
              },
              child: const Text('Save')),
        ],
      ),
    );
  }

  void _exportData() {
    // Placeholder: future implementation can collect profile + saved facilities
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Export data'),
        content: const Text('This will be available in a future update.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('OK'))
        ],
      ),
    );
  }

  Future<void> _clearCache() async {
    final sp = await SharedPreferences.getInstance();
    await sp.clear();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Local cache cleared')));
      setState(() {});
    }
  }
}
