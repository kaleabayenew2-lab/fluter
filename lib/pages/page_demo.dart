import 'package:flutter/material.dart';
import 'help.dart';
import '../tailwind.dart';

class PageDemo extends StatelessWidget {
  const PageDemo({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Deprecated', style: AppTailwind.heading2),
        backgroundColor: AppTailwind.primaryBlue,
      ),
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(AppTailwind.spacing4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Page Demo removed',
                  style: AppTailwind.heading2),
              const SizedBox(height: AppTailwind.spacing2),
              const Text(
                  'This demo page was removed. Use the Help & FAQ for documentation and support.'),
              const SizedBox(height: AppTailwind.spacing3),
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
