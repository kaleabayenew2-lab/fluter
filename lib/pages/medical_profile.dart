import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/auth.dart';

class MedicalProfilePage extends StatefulWidget {
  const MedicalProfilePage({super.key});

  @override
  State<MedicalProfilePage> createState() => _MedicalProfilePageState();
}

class _MedicalProfilePageState extends State<MedicalProfilePage> {
  final AuthService _auth = AuthService.instance;
  final TextEditingController _conditionsController = TextEditingController();
  final TextEditingController _allergiesController = TextEditingController();
  final TextEditingController _medsController = TextEditingController();
  final FocusNode _conditionsFocus = FocusNode();
  final FocusNode _allergiesFocus = FocusNode();
  final FocusNode _medsFocus = FocusNode();

  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _history = [];

  @override
  void initState() {
    super.initState();
    _auth.init().then((_) async {
      _load();
      await _loadHistory();
    });
    _auth.addListener(_load);
  }

  @override
  void dispose() {
    _auth.removeListener(_load);
    _conditionsController.dispose();
    _allergiesController.dispose();
    _medsController.dispose();
    _conditionsFocus.dispose();
    _allergiesFocus.dispose();
    _medsFocus.dispose();
    super.dispose();
  }

  void _load() {
    () async {
      try {
        // Do not call _auth.init() here. init() is invoked from initState.
        Map<String, dynamic>? u = _auth.user;
        try {
          final fetched = await _auth.fetchProfile();
          if (fetched != null) u = fetched;
        } catch (_) {}
        if (!mounted) return;
        setState(() {
          if (u == null) {
            _conditionsController.text = '';
            _allergiesController.text = '';
            _medsController.text = '';
          } else {
            final mc = u['medicalConditions'];
            _conditionsController.text = mc is List
                ? mc.join(', ')
                : (u['medicalConditions'] ?? '').toString();
            final al = u['allergies'];
            _allergiesController.text =
                al is List ? al.join(', ') : (u['allergies'] ?? '').toString();
            final md = u['medications'];
            _medsController.text = md is List
                ? md.join(', ')
                : (u['medications'] ?? '').toString();
          }
        });
      } catch (_) {}
    }();
  }

  List<String> _parseList(String s) =>
      s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  Future<void> _save() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _auth.updateProfile({
        'medicalConditions': _parseList(_conditionsController.text),
        'allergies': _parseList(_allergiesController.text),
        'medications': _parseList(_medsController.text),
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Medical profile saved')));
      await _addToHistory({
        'medicalConditions': _parseList(_conditionsController.text),
        'allergies': _parseList(_allergiesController.text),
        'medications': _parseList(_medsController.text),
        'savedAt': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadHistory() async {
    try {
      final sp = await SharedPreferences.getInstance();
      final s = sp.getString('medical_profile_history');
      if (s == null || s.isEmpty) {
        _history = [];
        return;
      }
      final list = jsonDecode(s) as List<dynamic>;
      _history = list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (mounted) setState(() {});
    } catch (_) {
      _history = [];
    }
  }

  Future<void> _addToHistory(Map<String, dynamic> entry) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final s = sp.getString('medical_profile_history');
      List<dynamic> list = [];
      if (s != null && s.isNotEmpty) list = jsonDecode(s) as List<dynamic>;
      list.insert(0, entry);
      if (list.length > 50) list = list.sublist(0, 50);
      await sp.setString('medical_profile_history', jsonEncode(list));
      await _loadHistory();
    } catch (_) {}
  }

  Future<void> _addItem(String kind) async {
    final TextEditingController c = TextEditingController();
    final title = kind == 'condition'
        ? 'Add condition'
        : kind == 'allergy'
            ? 'Add allergy'
            : 'Add medication';
    final label = kind == 'condition'
        ? 'Condition'
        : kind == 'allergy'
            ? 'Allergy'
            : 'Medication';

    final res = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          decoration: InputDecoration(labelText: label),
          autofocus: true,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, c.text.trim()),
              child: const Text('Add')),
        ],
      ),
    );

    if (res == null || res.isEmpty) return;

    setState(() {
      List<String> parse(String s) =>
          s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

      if (kind == 'condition') {
        final cur = _conditionsController.text.isEmpty
            ? []
            : parse(_conditionsController.text);
        cur.add(res);
        _conditionsController.text = cur.join(', ');
      } else if (kind == 'allergy') {
        final cur = _allergiesController.text.isEmpty
            ? []
            : parse(_allergiesController.text);
        cur.add(res);
        _allergiesController.text = cur.join(', ');
      } else {
        final cur =
            _medsController.text.isEmpty ? [] : parse(_medsController.text);
        cur.add(res);
        _medsController.text = cur.join(', ');
      }
    });
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete profile data'),
        content: const Text(
            'This will remove your saved medical profile (conditions, allergies, medications). Continue?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _loading = true;
    });
    try {
      await _auth.updateProfile(
          {'medicalConditions': [], 'allergies': [], 'medications': []});
      setState(() {
        _conditionsController.text = '';
        _allergiesController.text = '';
        _medsController.text = '';
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Profile cleared')));
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to delete: $e')));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Medical Profile'),
          bottom:
              const TabBar(tabs: [Tab(text: 'Profile'), Tab(text: 'History')]),
          actions: [
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (v == 'add_condition') return _addItem('condition');
                if (v == 'add_allergy') return _addItem('allergy');
                if (v == 'add_med') return _addItem('medication');
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                    value: 'add_condition', child: Text('Add condition')),
                const PopupMenuItem(
                    value: 'add_allergy', child: Text('Add allergy')),
                const PopupMenuItem(
                    value: 'add_med', child: Text('Add medication')),
              ],
            )
          ],
        ),
        body: TabBarView(
          children: [
            // Profile tab
            Stack(
              children: [
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text('Saved Profile',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                Text(
                                    'Conditions: ${_conditionsController.text.isNotEmpty ? _conditionsController.text : '-'}'),
                                const SizedBox(height: 6),
                                Text(
                                    'Allergies: ${_allergiesController.text.isNotEmpty ? _allergiesController.text : '-'}'),
                                const SizedBox(height: 6),
                                Text(
                                    'Medications: ${_medsController.text.isNotEmpty ? _medsController.text : '-'}'),
                                const SizedBox(height: 12),
                                Row(children: [
                                  ElevatedButton.icon(
                                      onPressed: () {
                                        FocusScope.of(context)
                                            .requestFocus(_conditionsFocus);
                                      },
                                      icon: const Icon(Icons.edit),
                                      label: const Text('Edit')),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                      onPressed: _loading
                                          ? null
                                          : () => _confirmDelete(),
                                      icon: const Icon(Icons.delete),
                                      label: const Text('Delete')),
                                ])
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text('Medical Conditions',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                TextField(
                                    controller: _conditionsController,
                                    focusNode: _conditionsFocus,
                                    minLines: 1,
                                    maxLines: 3,
                                    decoration: const InputDecoration(
                                        hintText: 'Comma separated')),
                                const SizedBox(height: 12),
                                const Text('Allergies',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                TextField(
                                    controller: _allergiesController,
                                    focusNode: _allergiesFocus,
                                    minLines: 1,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                        hintText: 'Comma separated')),
                                const SizedBox(height: 12),
                                const Text('Medications',
                                    style:
                                        TextStyle(fontWeight: FontWeight.bold)),
                                const SizedBox(height: 8),
                                TextField(
                                    controller: _medsController,
                                    focusNode: _medsFocus,
                                    minLines: 1,
                                    maxLines: 3,
                                    decoration: const InputDecoration(
                                        hintText: 'Comma separated')),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_error != null)
                          Text(_error!,
                              style: const TextStyle(color: Colors.red)),
                        const Spacer(),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: _loading ? null : _save,
                                child: _loading
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white))
                                    : const Text('Save'),
                              ),
                            ),
                          ],
                        )
                      ],
                    ),
                  ),
                ),
                if (_loading)
                  Container(
                      color: Colors.black26,
                      child: const Center(child: CircularProgressIndicator())),
              ],
            ),
            // History tab
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: _history.isEmpty
                    ? const Center(child: Text('No history'))
                    : ListView.separated(
                        itemCount: _history.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final h = _history[i];
                          final savedAt = h['savedAt'] as String?;
                          final date = savedAt != null
                              ? DateTime.tryParse(savedAt)?.toLocal()
                              : null;
                          final conditions =
                              (h['medicalConditions'] as List<dynamic>?)
                                      ?.join(', ') ??
                                  '-';
                          final allergies =
                              (h['allergies'] as List<dynamic>?)?.join(', ') ??
                                  '-';
                          final meds = (h['medications'] as List<dynamic>?)
                                  ?.join(', ') ??
                              '-';
                          return ExpansionTile(
                            title: Text(date != null
                                ? '${date.toLocal()}'
                                : 'Saved profile'),
                            children: [
                              ListTile(
                                  title: const Text('Conditions'),
                                  subtitle: Text(conditions)),
                              ListTile(
                                  title: const Text('Allergies'),
                                  subtitle: Text(allergies)),
                              ListTile(
                                  title: const Text('Medications'),
                                  subtitle: Text(meds)),
                            ],
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
