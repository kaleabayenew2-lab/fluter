import 'package:flutter/material.dart';
import '../tailwind.dart';

class CommunityPage extends StatelessWidget {
  const CommunityPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Community & Crowdsourcing', style: AppTailwind.heading2),
        backgroundColor: AppTailwind.primaryBlue,
      ),
      body: const Padding(
        padding: EdgeInsets.all(AppTailwind.spacing4),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Community Features',
                  style: AppTailwind.heading2),
              SizedBox(height: AppTailwind.spacing2),
              Text('• Submit New Facility'),
              Text('• Update Facility Information'),
              Text('• Community Forum / Reviews'),
              Text('• Crowdsourced Updates'),
            ]),
      ),
    );
  }
}
