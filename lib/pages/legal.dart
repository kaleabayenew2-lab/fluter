import 'package:flutter/material.dart';
import '../tailwind.dart';

class LegalPage extends StatelessWidget {
  const LegalPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('About & Legal', style: AppTailwind.heading2),
        backgroundColor: AppTailwind.primaryBlue,
      ),
      body: const Padding(
        padding: EdgeInsets.all(AppTailwind.spacing4),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('About GondarMedLocate',
                  style: AppTailwind.heading2),
              SizedBox(height: AppTailwind.spacing2),
              Text('• Privacy Policy'),
              Text('• Terms of Service'),
              Text('• Open Source Licenses'),
              Text('• Version Information'),
            ]),
      ),
    );
  }
}
