import 'package:flutter/material.dart';

class SecondaryFeaturesPage extends StatelessWidget {
  const SecondaryFeaturesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Additional Features')),
      body: const Padding(
        padding: EdgeInsets.all(16.0),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Secondary Features',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text('• Appointments (if integrated)'),
              Text('• Medicine Price Checker'),
              Text('• Vaccination Schedules'),
              Text('• Health Articles / News'),
              Text('• Hospital Compare / Insurance Info'),
              Text('• Telemedicine Links / Donate'),
            ]),
      ),
    );
  }
}
