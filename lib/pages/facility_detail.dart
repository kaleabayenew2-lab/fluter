import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher_string.dart';
import '../tailwind.dart';

class FacilityDetailPage extends StatelessWidget {
  final Map<String, dynamic> facility;
  const FacilityDetailPage({super.key, required this.facility});

  @override
  Widget build(BuildContext context) {
    final loc = facility['location'];
    String coords = '';
    if (loc is Map &&
        loc['coordinates'] is List &&
        (loc['coordinates'] as List).length >= 2) {
      final c = List.from(loc['coordinates']);
      coords = '${c[1]},${c[0]}';
    }

    final services = (facility['services'] is List)
        ? (facility['services'] as List).join(', ')
        : (facility['services'] ?? 'N/A');

    return Scaffold(
      appBar: AppBar(title: Text(facility['name'] ?? 'Facility')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(facility['name'] ?? 'Unnamed',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (facility['address'] != null)
            Text('Address: ${facility['address']}'),
          if (facility['ownership'] != null)
            Builder(builder: (_) {
              final o = facility['ownership'].toString();
              final display =
                  o.isNotEmpty ? '${o[0].toUpperCase()}${o.substring(1)}' : o;
              return Text('Ownership: $display');
            }),
          if (facility['phone'] != null) Text('Phone: ${facility['phone']}'),
          if (facility['email'] != null) Text('Email: ${facility['email']}'),
          const SizedBox(height: 12),
          const SizedBox(height: 12),
          Builder(builder: (_) {
            final s = facility['services'];
            String servicesDisplay = 'N/A';
            if (s is List) {
              servicesDisplay = (s.map((it) {
                if (it is String) return it;
                if (it is Map) {
                  return (it['name'] ?? it['label'] ?? it.toString());
                }
                return it.toString();
              }).toList())
                  .join(', ');
              if (servicesDisplay.isEmpty) servicesDisplay = 'N/A';
            } else if (s != null) {
              servicesDisplay = s.toString();
            }
            return Text('Services: $servicesDisplay');
          }),
          const SizedBox(height: 12),
          Row(children: [
            ElevatedButton.icon(
                onPressed: () {
                  final phone = facility['phone'];
                  if (phone != null) launchUrlString('tel:$phone');
                },
                icon: const Icon(Icons.call),
                label: const Text('Call')),
            const SizedBox(width: 8),
            ElevatedButton.icon(
                onPressed: () {
                  if (coords.isNotEmpty) {
                    final url =
                        'https://www.google.com/maps/search/?api=1&query=$coords';
                    launchUrlString(url);
                  }
                },
                icon: const Icon(Icons.directions),
                label: const Text('Directions')),
          ])
        ]),
      ),
    );
  }
}
