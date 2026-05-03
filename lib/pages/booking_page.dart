import 'package:flutter/material.dart';

class BookingPage extends StatefulWidget {
  const BookingPage({super.key});

  @override
  State<BookingPage> createState() => _BookingPageState();
}

class _BookingPageState extends State<BookingPage> {
  final _facilityController = TextEditingController();
  final _dateController = TextEditingController();
  final _timeController = TextEditingController();
  final _reasonController = TextEditingController();
  bool _isLoading = false;
  String? _error;
  String? _successMessage;
  List<Map<String, dynamic>> _availableFacilities = [];

  @override
  void initState() {
    super.initState();
    _loadAvailableFacilities();
  }

  Future<void> _loadAvailableFacilities() async {
    // Simulate loading delay
    await Future.delayed(const Duration(seconds: 1));
    
    setState(() {
      // Sample available facilities
      _availableFacilities = [
        {
          'id': '1',
          'name': 'City General Hospital',
          'type': 'hospital',
          'specialties': ['Emergency', 'Surgery', 'Pediatrics']
        },
        {
          'id': '2',
          'name': 'Central Pharmacy',
          'type': 'pharmacy',
          'services': ['Prescription', 'OTC Medicines']
        },
        {
          'id': '3',
          'name': 'St. Paul Medical Center',
          'type': 'hospital',
          'specialties': ['Cardiology', 'Neurology']
        },
        {
          'id': '4',
          'name': 'Family Pharmacy',
          'type': 'pharmacy',
          'services': ['Family Medicine', 'Vitamins']
        }
      ];
    });
  }

  Future<void> _bookAppointment() async {
    if (_facilityController.text.isEmpty || 
        _dateController.text.isEmpty || 
        _timeController.text.isEmpty || 
        _reasonController.text.isEmpty) {
      setState(() => _error = 'Please fill all fields');
      return;
    }

    setState(() => _isLoading = true);
    _error = null;

    try {
      // Simulate API call
      await Future.delayed(const Duration(seconds: 2));
      
      setState(() {
        _successMessage = 'Appointment booked successfully! Your booking ID: BK${DateTime.now().millisecondsSinceEpoch % 10000}';
      });

      // Navigate back to home after successful booking
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/home');
        }
      });
    } catch (e) {
      setState(() => _error = 'Booking failed. Please try again.');
    } finally {
      setState(() => _isLoading = false);
    }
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
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Book Appointment',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 32),
              
              // Facility Selection
              InkWell(
                onTap: () => _showFacilitySelectionDialog(),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.local_hospital, color: Colors.blue),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _selectedFacility != null 
                              ? _availableFacilities.firstWhere((f) => f['id'] == _selectedFacility)['name']
                              : 'Select Facility',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      Icon(Icons.arrow_drop_down, color: Colors.grey),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              
              // Date and Time Selection
              TextField(
                controller: _dateController,
                decoration: const InputDecoration(
                  labelText: 'Appointment Date',
                  prefixIcon: Icon(Icons.calendar_today),
                  border: OutlineInputBorder(),
                ),
                readOnly: true,
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365)),
                  );
                  if (date != null) {
                    _dateController.text = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
                  }
                },
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _timeController,
                decoration: const InputDecoration(
                  labelText: 'Preferred Time',
                  prefixIcon: Icon(Icons.access_time),
                  border: OutlineInputBorder(),
                ),
                readOnly: true,
                onTap: () async {
                  final time = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.now(),
                  );
                  if (time != null) {
                    _timeController.text = '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
                  }
                },
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _reasonController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Reason for Visit',
                  prefixIcon: Icon(Icons.note),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _bookAppointment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Book Appointment'),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () {
                  Navigator.of(context).pushNamed('/home');
                },
                child: const Text('Back to Home'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String? _selectedFacility;

  Future<DateTime?> _showDatePicker(BuildContext context, {required DateTime initialDate}) async {
    return await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
  }

  Future<TimeOfDay?> _showTimePicker(BuildContext context, {required TimeOfDay initialTime}) async {
    return await showTimePicker(
      context: context,
      initialTime: initialTime,
    );
  }

  void _showFacilitySelectionDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(
                    color: Colors.blue,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Select Facility',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                
                // Facility List
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _availableFacilities.length,
                    itemBuilder: (context, index) {
                      final facility = _availableFacilities[index];
                      return ListTile(
                        leading: Icon(
                          facility['type'] == 'hospital' 
                              ? Icons.local_hospital 
                              : Icons.local_pharmacy,
                          color: facility['type'] == 'hospital' 
                              ? Colors.red 
                              : Colors.blue,
                        ),
                        title: Text(facility['name']),
                        subtitle: Text(facility['type'].toUpperCase()),
                        onTap: () {
                          Navigator.of(context).pop();
                          setState(() {
                            _selectedFacility = facility['id'];
                            _facilityController.text = facility['name'];
                          });
                        },
                      );
                    },
                  ),
                ),
                
                // Close Button
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showFacilityDetails() {
    if (_selectedFacility == null) return;
    
    final facility = _availableFacilities.firstWhere((f) => f['id'] == _selectedFacility);
    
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
              maxHeight: MediaQuery.of(context).size.height * 0.8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: facility['type'] == 'hospital' ? Colors.red.shade50 : Colors.blue.shade50,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                    ),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        facility['type'] == 'hospital' ? Icons.local_hospital : Icons.local_pharmacy,
                        color: facility['type'] == 'hospital' ? Colors.red : Colors.blue,
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        facility['name'],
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
                        // Facility Type Badge
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: facility['type'] == 'hospital' ? Colors.red : Colors.blue,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            facility['type'].toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        
                        // Details based on type
                        if (facility['type'] == 'hospital') ...[
                          _buildHospitalInfo(facility),
                        ] else if (facility['type'] == 'pharmacy') ...[
                          _buildPharmacyInfo(facility),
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
                                  setState(() {
                                    _facilityController.text = facility['name'];
                                  });
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  padding: const EdgeInsets.symmetric(vertical: 12),
                                ),
                                child: const Text('Select This Facility'),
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

  Widget _buildHospitalInfo(Map<String, dynamic> facility) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Available Specialties:',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: (facility['specialties'] as List).map<Widget>((specialty) {
            return Chip(
              label: specialty,
              backgroundColor: Colors.red.shade100,
              side: BorderSide(color: Colors.red),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        const Text(
          'Emergency Services Available 24/7',
          style: TextStyle(
            color: Colors.red,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildPharmacyInfo(Map<String, dynamic> facility) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Available Services:',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: (facility['services'] as List).map<Widget>((service) {
            return Chip(
              label: service,
              backgroundColor: Colors.blue.shade100,
              side: BorderSide(color: Colors.blue),
            );
          }).toList(),
        ),
        const SizedBox(height: 16),
        const Text(
          'Prescription and OTC Medicines Available',
          style: TextStyle(
            color: Colors.blue,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}
