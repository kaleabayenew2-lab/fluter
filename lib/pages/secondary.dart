import 'package:flutter/material.dart';
import '../tailwind.dart';

class SecondaryFeaturesPage extends StatelessWidget {
  const SecondaryFeaturesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Additional Features', style: AppTailwind.heading2),
        backgroundColor: AppTailwind.primaryBlue,
      ),
      body: const Padding(
        padding: EdgeInsets.all(AppTailwind.spacing4),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Secondary Features',
                  style: AppTailwind.heading2),
              SizedBox(height: AppTailwind.spacing2),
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
