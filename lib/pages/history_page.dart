import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import '../tailwind.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _historyItems = [];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
    });
    
    // Simulate loading delay
    await Future.delayed(const Duration(seconds: 1));
    
    setState(() {
      _isLoading = false;
      // Sample history data
      _historyItems = [
        {
          'id': '1',
          'facility': 'City General Hospital',
          'type': 'hospital',
          'date': '2024-05-02 10:30 AM',
          'status': 'completed',
          'doctor': 'Dr. John Smith',
          'department': 'Emergency'
        },
        {
          'id': '2',
          'facility': 'Central Pharmacy',
          'type': 'pharmacy',
          'date': '2024-05-01 02:15 PM',
          'status': 'completed',
          'medication': 'Amoxicillin',
          'pharmacist': 'Jane Doe'
        },
        {
          'id': '3',
          'facility': 'St. Paul Medical Center',
          'type': 'hospital',
          'date': '2024-04-28 09:00 AM',
          'status': 'completed',
          'doctor': 'Dr. Sarah Johnson',
          'department': 'Cardiology',
          'procedure': 'ECG'
        },
        {
          'id': '4',
          'facility': 'Family Pharmacy',
          'type': 'pharmacy',
          'date': '2024-04-15 04:45 PM',
          'status': 'pending',
          'medication': 'Vitamin D',
          'pharmacist': 'Mike Wilson'
        },
        {
          'id': '5',
          'facility': 'Emergency Care Unit',
          'type': 'hospital',
          'date': '2024-04-10 11:30 PM',
          'status': 'completed',
          'doctor': 'Dr. Robert Brown',
          'department': 'Trauma',
          'procedure': 'X-Ray'
        }
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Image.asset(
          'assets/images/logo.png',
          height: 30,
        ),
        backgroundColor: Colors.blue,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // Header
                Container(
                  padding: EdgeInsets.all(AppTailwind.spacing3),
                  decoration: BoxDecoration(
                    color: AppTailwind.primaryBlue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(AppTailwind.radiusMedium),
                  ),
                  child: Column(
                    children: [
                      Icon(Icons.history, color: AppTailwind.primaryBlue, size: 48),
                      SizedBox(height: AppTailwind.spacing2),
                      Text(
                        'Medical History',
                        style: AppTailwind.heading2.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                
                // History List
                Expanded(
                  child: ListView.builder(
                    itemCount: _historyItems.length,
                    itemBuilder: (context, index) {
                      final item = _historyItems[index];
                      return Card(
                        margin: EdgeInsets.symmetric(horizontal: AppTailwind.spacing4, vertical: AppTailwind.spacing2),
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppTailwind.radiusMedium),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(AppTailwind.radiusMedium),
                          onTap: () => _showDetailsPopup(item),
                          child: Padding(
                            padding: EdgeInsets.all(AppTailwind.spacing3),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item['facility'],
                                            style: const TextStyle(
                                              fontSize: 18,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            item['type'],
                                            style: TextStyle(
                                              fontSize: 14,
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          item['date'],
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade500,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: _getStatusColor(item['status']),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            item['status'],
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Icon(
                                      item['type'] == 'hospital' ? Icons.local_hospital : Icons.local_pharmacy,
                                      color: item['type'] == 'hospital' ? Colors.red : Colors.blue,
                                      size: 16,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Tap for details',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade500,
                                        ),
                                      ),
                                    ),
                                    Icon(Icons.arrow_forward_ios, color: Colors.grey.shade500, size: 16),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return Colors.green;
      case 'pending':
        return Colors.orange;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _buildHospitalDetails(Map<String, dynamic> item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.person, color: Colors.blue, size: 16),
            const SizedBox(width: 8),
            Text(
              'Doctor: ${item['doctor']}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.local_hospital, color: Colors.red, size: 16),
            const SizedBox(width: 8),
            Text('Department: ${item['department']}'),
          ],
        ),
        if (item['procedure'] != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.medical_services, color: Colors.green, size: 16),
              const SizedBox(width: 8),
              Text('Procedure: ${item['procedure']}'),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPharmacyDetails(Map<String, dynamic> item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.person, color: Colors.blue, size: 16),
            const SizedBox(width: 8),
            Text(
              'Pharmacist: ${item['pharmacist']}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(Icons.medication, color: Colors.purple, size: 16),
            const SizedBox(width: 8),
            Text('Medication: ${item['medication']}'),
          ],
        ),
      ],
    );
  }

  void _showDetailsPopup(Map<String, dynamic> item) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 8,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: item['type'] == 'hospital' ? Colors.red.shade50 : Colors.blue.shade50,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        item['type'] == 'hospital' ? Icons.local_hospital : Icons.local_pharmacy,
                        color: item['type'] == 'hospital' ? Colors.red : Colors.blue,
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item['facility'],
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                
                // Content
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Status Badge
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Status',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: _getStatusColor(item['status']),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                item['status'],
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        
                        // Date and Time
                        Row(
                          children: [
                            Icon(Icons.calendar_today, color: Colors.grey, size: 16),
                            const SizedBox(width: 8),
                            Text(item['date']),
                          ],
                        ),
                        const SizedBox(height: 16),
                        
                        // Details based on type
                        if (item['type'] == 'hospital') ...[
                          _buildHospitalDetails(item),
                        ] else if (item['type'] == 'pharmacy') ...[
                          _buildPharmacyDetails(item),
                        ],
                        
                        const SizedBox(height: 24),
                        
                        // Action Buttons
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                },
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                child: const Text('Close'),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  // Add action for booking similar appointment
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                child: const Text('Book Again'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}