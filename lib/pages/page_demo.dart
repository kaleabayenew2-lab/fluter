import 'package:flutter/material.dart';
import 'help.dart';

class PageDemo extends StatelessWidget {
  const PageDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Deprecated')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Page Demo removed',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                  'This demo page was removed. Use the Help & FAQ for documentation and support.'),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const HelpPage()));
                },
                child: const Text('Open Help & FAQ'),
              )
            ],
          ),
        ),
      ),
    );
  }
}
