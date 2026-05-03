import 'package:flutter/material.dart';
import '../services/api.dart';
import '../services/notifications.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import '../tailwind.dart';

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key});

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  bool _loading = false;
  final List<Map<String, dynamic>> _pendingAttachments = [];

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final Map<String, dynamic> payload = {
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'message': _message.text.trim(),
      };
      if (_pendingAttachments.isNotEmpty) {
        payload['attachments'] = _pendingAttachments;
      }
      // ensure payload serializable
      final res = await Api.post('/feedback', payload);
      if (!mounted) return;
      final entry = res['entry'];
      // save last feedback id for unauthenticated notification lookup
      if (entry != null && entry['id'] != null) {
        await NotificationsService.setLastFeedbackId(entry['id'].toString());
      }
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Feedback sent — thank you')));
      _name.clear();
      _email.clear();
      _message.clear();
      setState(() {
        _pendingAttachments.clear();
      });
    } catch (e) {
      // fallback: open mail client
      final subject = Uri.encodeComponent('FindMed Feedback');
      final body = Uri.encodeComponent(
          '${_message.text}\n\nFrom: ${_name.text} <${_email.text}>');
      final mailto =
          'mailto:support@findmed.example?subject=$subject&body=$body';
      try {
        final uri = Uri.parse(mailto);
        await launchUrl(uri);
      } catch (_) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to send feedback: $e')));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickAndUpload() async {
    try {
      final result = await FilePicker.platform.pickFiles(withData: true);
      if (result == null || result.files.isEmpty) return;
      final picked = result.files.first;
      final bases = ['http://10.0.2.2:5000', 'http://localhost:5000'];
      Map<String, dynamic>? uploaded;
      for (final b in bases) {
        try {
          final uri = Uri.parse('$b/api/uploads');
          final request = http.MultipartRequest('POST', uri);
          if (picked.bytes != null) {
            request.files.add(http.MultipartFile.fromBytes(
                'file', picked.bytes!,
                filename: picked.name));
          } else if (picked.path != null) {
            request.files
                .add(await http.MultipartFile.fromPath('file', picked.path!));
          } else
            continue;
          final streamed =
              await request.send().timeout(const Duration(seconds: 15));
          final resp = await http.Response.fromStream(streamed);
          if (resp.statusCode >= 200 && resp.statusCode < 300) {
            try {
              uploaded = jsonDecode(resp.body) as Map<String, dynamic>;
              break;
            } catch (_) {}
          }
        } catch (e) {}
      }
      if (uploaded != null) {
        setState(() {
          _pendingAttachments.add({
            'url': uploaded?['url'] ?? uploaded?['filename'] ?? picked.name,
            'filename': uploaded?['filename'] ?? picked.name,
            'type': uploaded?['type'] ?? 'file'
          });
        });
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Upload failed')));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Attachment error: $e')));
      }
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Send Feedback')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('We appreciate your feedback',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  decoration:
                      const InputDecoration(labelText: 'Your name (optional)'),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _email,
                  decoration:
                      const InputDecoration(labelText: 'Email (optional)'),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _message,
                  decoration: const InputDecoration(labelText: 'Message'),
                  minLines: 4,
                  maxLines: 8,
                  validator: (v) => v != null && v.trim().length >= 5
                      ? null
                      : 'Please enter at least 5 characters',
                ),
                const SizedBox(height: 12),
                Row(children: [
                  IconButton(
                      onPressed: _pickAndUpload,
                      icon: const Icon(Icons.attach_file)),
                  Expanded(
                      child: ElevatedButton(
                    onPressed: _loading ? null : _submit,
                    child: _loading
                        ? const CircularProgressIndicator()
                        : const Text('Send'),
                  )),
                ]),
                if (_pendingAttachments.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                      children: _pendingAttachments
                          .map((a) => Padding(
                              padding: const EdgeInsets.all(4),
                              child:
                                  Chip(label: Text(a['filename'] ?? 'file'))))
                          .toList())
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
