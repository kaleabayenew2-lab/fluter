import 'package:flutter/material.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final List<Map<String, String>> _reports = [
    {
      'title': 'Broken equipment at clinic',
      'date': '2025-12-01',
      'status': 'Open'
    },
    {
      'title': 'Stockout: painkillers',
      'date': '2025-11-21',
      'status': 'Closed'
    },
  ];

  void _createReport() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final title = TextEditingController();
        final desc = TextEditingController();
        return Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: title,
                    decoration: const InputDecoration(labelText: 'Title')),
                TextField(
                    controller: desc,
                    decoration:
                        const InputDecoration(labelText: 'Description')),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ElevatedButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Cancel')),
                    const SizedBox(width: 8),
                    ElevatedButton(
                        onPressed: () {
                          if (title.text.isNotEmpty) {
                            setState(() => _reports.insert(0, {
                                  'title': title.text,
                                  'date': DateTime.now()
                                      .toIso8601String()
                                      .split('T')
                                      .first,
                                  'status': 'Open'
                                }));
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text('Report created')));
                          }
                        },
                        child: const Text('Submit')),
                  ],
                )
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            children: [
              ElevatedButton.icon(
                  onPressed: _createReport,
                  icon: const Icon(Icons.add),
                  label: const Text('Create Report')),
              const SizedBox(height: 12),
              Expanded(
                child: ListView.builder(
                  itemCount: _reports.length,
                  itemBuilder: (_, i) {
                    final r = _reports[i];
                    return Card(
                      child: ListTile(
                        title: Text(r['title'] ?? ''),
                        subtitle: Text('${r['date']} • ${r['status']}'),
                        onTap: () => _showReportDetail(r),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showReportDetail(Map<String, String> r) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(r['title'] ?? ''),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Date: ${r['date']}'),
            const SizedBox(height: 8),
            Text('Status: ${r['status']}'),
            const SizedBox(height: 8),
            const Text('Details:'),
            const Text('No further details provided.'),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'))
        ],
      ),
    );
  }
}
