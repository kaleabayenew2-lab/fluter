import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../tailwind.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const _appName = 'FindMed';
  static const _version = '0.0.1';
  static const _description =
      'FindMed helps you locate nearby healthcare facilities, view details and contact information, save favorites, and connect with our Telegram bot for quick assistance.';
  static const _website = 'https://example.com';
  static const _privacy = 'https://example.com/privacy';
  static const _terms = 'https://example.com/terms';
  static const _changelog = 'https://example.com/changelog';
  static const _roadmap = 'https://example.com/roadmap';
  static const _supportEmail = 'support@example.com';
  static const _repo = 'https://github.com/your/repo';

  Future<void> _openLink(String url) async {
    final uri = Uri.parse(url);
    try {
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        // fallback ignored
      }
    } catch (_) {
      // ignore errors
    }
  }

  Future<void> _sendEmail(String to,
      {String subject = '', String body = ''}) async {
    final uri = Uri(
      scheme: 'mailto',
      path: to,
      queryParameters: {
        if (subject.isNotEmpty) 'subject': subject,
        if (body.isNotEmpty) 'body': body,
      },
    );
    await _openLink(uri.toString());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('About', style: AppTailwind.heading2),
        backgroundColor: AppTailwind.primaryBlue,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(AppTailwind.spacing4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    radius: 36,
                    child: Icon(Icons.local_hospital, size: 36),
                  ),
                  SizedBox(width: AppTailwind.spacing3),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(_appName,
                          style: TextStyle(
                              fontSize: 22, fontWeight: FontWeight.bold)),
                      SizedBox(height: AppTailwind.spacing1),
                      Text('Version $_version',
                          style: const TextStyle(color: Colors.grey)),
                    ],
                  )
                ],
              ),
              const SizedBox(height: 16),

              Text(_description),
              const SizedBox(height: 16),

              // Mission & Vision
              ExpansionTile(
                title: const Text('Mission'),
                children: const [
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                        'To make trusted healthcare information and nearby facility access available to everyone, quickly and reliably.'),
                  )
                ],
              ),
              ExpansionTile(
                title: const Text('Vision'),
                children: const [
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                        'A world where anyone can find the right care when they need it, supported by accurate data and community feedback.'),
                  )
                ],
              ),

              const SizedBox(height: 12),

              // Key features
              const Text('Key features',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Padding(
                padding: EdgeInsets.only(left: AppTailwind.spacing2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text('• Find nearby hospitals, pharmacies and clinics'),
                    Text(
                        '• Detailed facility info: contact, address, hours, services'),
                    Text('• Directions and map links'),
                    Text('• Save favorites and rate facilities'),
                    Text('• Admin-created announcements and reminders'),
                    Text(
                        '• Telegram bot integration for OTPs and quick lookup'),
                    Text('• Offline caching for favorites and recent searches'),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              // Roadmap and Changelog
              ExpansionTile(
                title: const Text('Roadmap & Upcoming features'),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Planned features:'),
                        const SizedBox(height: 6),
                        const Text('• Per-user saved searches and alerts'),
                        const Text(
                            '• Rich admin content: images, pinning, scheduled display'),
                        const Text('• Better analytics and admin reporting'),
                        const Text('• In-app chat and persistent messages'),
                        const Text(
                            '• Improved offline map support and routing'),
                        SizedBox(height: AppTailwind.spacing3),
                        TextButton(
                            onPressed: () => _openLink(_roadmap),
                            child: const Text('View full roadmap')),
                      ],
                    ),
                  )
                ],
              ),

              ExpansionTile(
                title: const Text('Changelog'),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('See recent releases and notable changes.'),
                        const SizedBox(height: AppTailwind.spacing2),
                        TextButton(
                            onPressed: () => _openLink(_changelog),
                            child: const Text('View changelog')),
                      ],
                    ),
                  )
                ],
              ),

              const SizedBox(height: 12),

              // Data & Privacy
              ExpansionTile(
                title: const Text('Data & Privacy'),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: const [
                        Text(
                            'We only collect data necessary for the app to function.'),
                        SizedBox(height: 6),
                        Text('• Personal data: name, email, phone (optional).'),
                        Text(
                            '• Usage data: searches, favorites, ratings (aggregated).'),
                        Text(
                            '• Location: only when you grant permission for map and emergency features.'),
                        SizedBox(height: 6),
                        Text(
                            'Data retention and deletion: contact support to request deletion of your account and personal data.'),
                        SizedBox(height: 6),
                        Text('For full details see our Privacy Policy.'),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(left: AppTailwind.spacing3, bottom: AppTailwind.spacing3),
                    child: TextButton(
                        onPressed: () => _openLink(_privacy),
                        child: const Text('Open privacy policy')),
                  )
                ],
              ),

              // Security
              ExpansionTile(
                title: const Text('Security & Safety'),
                children: const [
                  Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                        'We use standard HTTPS for all network requests. Sensitive data is stored securely and only when needed. Do not share credentials. Enable device lock for extra protection.'),
                  )
                ],
              ),

              const SizedBox(height: 12),

              // Support
              const Text('Support',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ElevatedButton.icon(
                    icon: const Icon(Icons.email),
                    label: const Text('Email Support'),
                    onPressed: () =>
                        _sendEmail(_supportEmail, subject: 'FindMed support'),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.web),
                    label: const Text('Website'),
                    onPressed: () => _openLink(_website),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.book),
                    label: const Text('Privacy policy'),
                    onPressed: () => _openLink(_privacy),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Open-source & Licenses
              const Text('Open-source & Licenses',
                  style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text(
                  'This app uses open-source packages. Tap below to view the full license list.'),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: _appName,
                  applicationVersion: _version,
                ),
                child: const Text('View licenses'),
              ),

              const SizedBox(height: 16),

              // Contributing & Repo
              ExpansionTile(
                title: const Text('Contribute / Report issues'),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Found a bug or want to contribute?'),
                        const SizedBox(height: 6),
                        const Text(
                            '• Open an issue or pull request on the project repository.'),
                        const SizedBox(height: 6),
                        TextButton(
                            onPressed: () => _openLink(_repo),
                            child: const Text('Open repository')),
                      ],
                    ),
                  )
                ],
              ),

              const SizedBox(height: 16),

              // Credits
              const Text('Credits',
                  style: AppTailwind.heading2),
              const SizedBox(height: AppTailwind.spacing2),
              const Text('• Development: FindMed team', style: AppTailwind.bodyMedium),
              const Text('• UI/UX: Design team', style: AppTailwind.bodyMedium),
              const Text('• Data contributors and local partners', style: AppTailwind.bodyMedium),
              const Text('• Special thanks to open-source community', style: AppTailwind.bodyMedium),

              const SizedBox(height: 16),

              Center(
                child: TextButton(
                  onPressed: () => _sendEmail(_supportEmail,
                      subject: 'Bug report / feature request'),
                  child: const Text('Report a bug or request a feature'),
                ),
              ),
              const SizedBox(height: AppTailwind.spacing8),
            ],
          ),
        ),
      ),
    );
  }
}
