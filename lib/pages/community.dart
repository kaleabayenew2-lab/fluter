import 'package:flutter/material.dart';

class CommunityPage extends StatelessWidget {
  const CommunityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Community & Crowdsourcing')),
      body: const Padding(
        padding: EdgeInsets.all(16.0),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Community Features',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text('• Submit New Facility'),
              Text('• Update Facility Information'),
              Text('• Community Forum / Reviews'),
              Text('• Crowdsourced Updates'),
            ]),
      ),
    );
  }
}
