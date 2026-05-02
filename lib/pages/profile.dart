import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth.dart';
import 'favorites.dart';
import 'medical_profile.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final AuthService _auth = AuthService.instance;
  final _formKey = GlobalKey<FormState>();
  String? _agentId;
  String? _agentFacilityType;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _ageController = TextEditingController();

  final TextEditingController _conditionsController = TextEditingController();
  final TextEditingController _allergiesController = TextEditingController();
  final TextEditingController _medsController = TextEditingController();

  bool _editing = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _auth.init().then((_) => _loadFromUser());
    _loadAgentInfo();
    _auth.addListener(_onAuth);
  }

  Future<void> _loadAgentInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final aid = prefs.getString('agentId');
      final ftype = prefs.getString('agentFacilityType');
      setState(() {
        _agentId = aid;
        _agentFacilityType = ftype;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuth);
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _ageController.dispose();
    _conditionsController.dispose();
    _allergiesController.dispose();
    _medsController.dispose();
    super.dispose();
  }

  void _onAuth() => _loadFromUser();

  void _loadFromUser() {
    final u = _auth.user;
    if (u == null) return;
    setState(() {
      _nameController.text = (u['fullName'] ?? u['name'] ?? '').toString();
      _emailController.text = (u['email'] ?? '').toString();
      _phoneController.text = (u['phone'] ?? '').toString();
      _ageController.text = (u['age']?.toString() ?? '');

      final mc = u['medicalConditions'];
      if (mc is List) {
        _conditionsController.text = mc.join(', ');
      } else {
        _conditionsController.text = (u['medicalConditions'] ?? '').toString();
      }

      final al = u['allergies'];
      if (al is List) {
        _allergiesController.text = al.join(', ');
      } else {
        _allergiesController.text = (u['allergies'] ?? '').toString();
      }

      final md = u['medications'];
      if (md is List) {
        _medsController.text = md.join(', ');
      } else {
        _medsController.text = (u['medications'] ?? '').toString();
      }
    });
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      String normalizePhone(String? raw) {
        if (raw == null) return '';
        var p = raw.trim();
        p = p.replaceAll(RegExp(r'[^0-9+]'), '');
        if (p.startsWith('0') && p.length == 10) return '+251${p.substring(1)}';
        if (p.startsWith('9') && p.length == 9) return '+251$p';
        return p;
      }

      final payload = <String, dynamic>{
        'fullName': _nameController.text.trim(),
        'phone': normalizePhone(_phoneController.text.trim()),
      };
      final age = int.tryParse(_ageController.text.trim());
      if (age != null) payload['age'] = age;

      List<String> parseList(String s) =>
          s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

      payload['medicalConditions'] = parseList(_conditionsController.text);
      payload['allergies'] = parseList(_allergiesController.text);
      payload['medications'] = parseList(_medsController.text);

      await _auth.updateProfile(payload);
      setState(() {
        _editing = false;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile saved')));
    } catch (e) {
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  void _logout() async {
    await _auth.logout();
    Navigator.popUntil(context, (route) => route.isFirst);
  }

  void _showChangePassword() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Change password'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                obscureText: true,
                decoration:
                    InputDecoration(labelText: 'Current password')),
            TextField(
                obscureText: true,
                decoration: InputDecoration(labelText: 'New password')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Save'))
        ],
      ),
    );
  }

  void _showConnectTelegramDialog() {
    final TextEditingController tgController = TextEditingController();

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Connect Telegram'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'To link Telegram, open the FindMed bot in Telegram and press the "Share my phone number" button. After sharing, you can enter the chat id below (optional) or just press Connect to have the app verify the link.'),
            const SizedBox(height: 8),
            TextField(
              controller: tgController,
              decoration: const InputDecoration(
                  labelText: 'Telegram chat id (optional) or username'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () async {
                final val = tgController.text.trim();
                Navigator.pop(context);
                setState(() => _loading = true);
                try {
                  // If user provided a chat id, try to notify the bot to verify linkage.
                  final botPort = int.tryParse(const String.fromEnvironment(
                          'BOT_PORT',
                          defaultValue: '3001')) ??
                      3001;
                  final botHost = Platform.isAndroid
                      ? 'http://10.0.2.2'
                      : 'http://127.0.0.1';
                  final uri = Uri.parse('$botHost:$botPort/connect');

                  String? chatToUse = val.isNotEmpty ? val : null;
                  // If user didn't enter a chat id, check backend whether user already shared contact
                  if (chatToUse == null) {
                    try {
                      final prof = await _auth.fetchProfile();
                      if (prof != null &&
                          (prof['telegramChatId'] ?? '') != '') {
                        // already linked
                        final name =
                            (prof['telegramUsername'] ?? prof['telegramChatId'])
                                    ?.toString() ??
                                '';
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                            content: Text('Already connected: $name')));
                        setState(() => _loading = false);
                        return;
                      }
                    } catch (_) {}
                  }

                  if (chatToUse == null) {
                    // still no chat id — ask user to share contact via Telegram first
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text(
                            'Please share your phone with the bot in Telegram first, then press Connect.')));
                  } else {
                    final body = jsonEncode({
                      'chatId': chatToUse,
                      'userId': _auth.user?['id'] ?? _auth.user?['_id'],
                      'fullName': _auth.user?['fullName'] ?? _auth.user?['name']
                    });
                    try {
                      final r = await http
                          .post(uri,
                              headers: {'Content-Type': 'application/json'},
                              body: body)
                          .timeout(const Duration(seconds: 5));
                      if (r.statusCode >= 200 && r.statusCode < 300) {
                        try {
                          final m = jsonDecode(r.body) as Map<String, dynamic>;
                          if (m['linked'] == true) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content:
                                        Text('Telegram connected correctly')));
                            await _auth.init();
                            setState(() {});
                          } else if (m['ok'] == true) {
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Confirmation sent to Telegram (check your messages)')));
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text('Connected: ${r.body}')));
                          }
                        } catch (_) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('Telegram linked and verified')));
                          await _auth.init();
                          setState(() {});
                        }
                      } else {
                        // Try to parse error message
                        try {
                          final err =
                              jsonDecode(r.body) as Map<String, dynamic>;
                          final msg = (err['message'] ?? r.body).toString();
                          if (msg.toLowerCase().contains('not linked') ||
                              msg.toLowerCase().contains('share your phone')) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                                content: Text(
                                    'Phone mismatch or not shared: $msg')));
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Link failed: $msg')));
                          }
                        } catch (_) {
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                              content: Text('Link failed: ${r.body}')));
                        }
                      }
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Link failed: $e')));
                    }
                  }
                } catch (e) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(e.toString())));
                } finally {
                  setState(() => _loading = false);
                }
              },
              child: const Text('Connect'))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          if (!_editing)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () => setState(() => _editing = true),
            )
        ],
      ),
      body: Stack(
        children: [
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: CircleAvatar(
                        radius: 48,
                        child: Text(
                          _nameController.text.isNotEmpty
                              ? _nameController.text[0]
                              : 'U',
                          style: const TextStyle(fontSize: 36),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Personal info card
                    if (_agentId != null) ...[
                      Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              (_agentFacilityType == 'pharmacy')
                                  ? Icons.local_pharmacy
                                  : Icons.medical_services,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text('Agent ID: $_agentId',
                                style: const TextStyle(fontSize: 14)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Personal Information',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _nameController,
                              decoration:
                                  const InputDecoration(labelText: 'Full name'),
                              readOnly: !_editing,
                              validator: (v) =>
                                  v != null && v.trim().length >= 2
                                      ? null
                                      : 'Enter name',
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _emailController,
                              decoration:
                                  const InputDecoration(labelText: 'Email'),
                              readOnly: true,
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _phoneController,
                              decoration:
                                  const InputDecoration(labelText: 'Phone'),
                              readOnly: !_editing,
                              keyboardType: TextInputType.phone,
                            ),
                            const SizedBox(height: 8),
                            TextFormField(
                              controller: _ageController,
                              decoration:
                                  const InputDecoration(labelText: 'Age'),
                              readOnly: !_editing,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // Medical profile (read-only here). Edit via dedicated page.
                    Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      child: ListTile(
                        title: const Text('Medical Profile',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 8),
                            if (_conditionsController.text.isNotEmpty)
                              Text('Conditions: ${_conditionsController.text}'),
                            if (_allergiesController.text.isNotEmpty)
                              Text('Allergies: ${_allergiesController.text}'),
                            if (_medsController.text.isNotEmpty)
                              Text('Medications: ${_medsController.text}'),
                            if (_conditionsController.text.isEmpty &&
                                _allergiesController.text.isEmpty &&
                                _medsController.text.isEmpty)
                              const Text('No medical profile set.'),
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const MedicalProfilePage())),
                      ),
                    ),

                    const SizedBox(height: 12),

                    Card(
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8)),
                      child: ListTile(
                        leading: const Icon(Icons.favorite),
                        title: const Text('Saved facilities'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const FavoritesPage())),
                      ),
                    ),

                    const SizedBox(height: 12),

                    if (_error != null) ...[
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                      const SizedBox(height: 8),
                    ],

                    Row(
                      children: [
                        if (_editing) ...[
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: _loading ? null : _saveProfile,
                              icon: _loading
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save),
                              label: const Text('Save'),
                            ),
                          ),
                        ] else ...[
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => setState(() => _editing = true),
                              icon: const Icon(Icons.edit),
                              label: const Text('Edit'),
                            ),
                          ),
                        ],
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _logout(),
                            icon: const Icon(Icons.logout),
                            label: const Text('Logout'),
                            style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.lock),
                        title: const Text('Change password'),
                        onTap: _showChangePassword,
                      ),
                    ),

                    const SizedBox(height: 8),

                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.send),
                        title: const Text('Connect Telegram Bot'),
                        subtitle: _auth.user != null &&
                                (_auth.user!['telegramUsername'] ?? '')
                                    .toString()
                                    .isNotEmpty
                            ? Text('Linked: ${_auth.user!['telegramUsername']}')
                            : null,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showConnectTelegramDialog(),
                      ),
                    ),

                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
          if (_loading)
            Container(
              color: Colors.black45,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
