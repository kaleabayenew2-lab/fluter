import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import '../services/auth.dart';
import '../services/api.dart';

class AgentPage extends StatefulWidget {
  const AgentPage({super.key});
  @override
  State<AgentPage> createState() => _AgentPageState();
}

class _AgentPageState extends State<AgentPage> {
  String _mode = 'choice'; // 'choice' | 'login' | 'register' | 'form'
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  String? _message;
  String? _facilityId;

  final AuthService _auth = AuthService.instance;
  // facility form fields
  String _facilityType = 'hospital';
  String _hospitalType = 'General Hospitals';
  final List<String> _hospitalTypeOptions = [
    'General Hospitals',
    'Specialized Hospitals',
    'Internal / Medical Hospitals',
    'Surgical Hospitals',
    'Maternal & Child Hospitals',
    'Teaching & Referral Hospitals',
    'Clinics & Primary Care Facilities'
  ];
  final Map<String, List<String>> _hospitalServicesByType = {
    'General Hospitals': [
      'Outpatient services (OPD)',
      'Inpatient services (admission)',
      'Emergency services',
      'General surgery',
      'Internal medicine care',
      'Laboratory services',
      'Pharmacy services',
      'Radiology (X-ray, ultrasound)',
      'Minor procedures',
      'Referral to specialized hospitals'
    ],
    'Specialized Hospitals': [
      'Specialized diagnosis',
      'Advanced medical treatment',
      'Specialized surgery',
      'Disease-specific care (cancer, heart, eye, etc.)',
      'Advanced imaging services',
      'Specialized laboratory tests',
      'Long-term treatment plans',
      'Specialist consultation',
      'Follow-up care',
      'Patient education for specific diseases'
    ],
    'Internal / Medical Hospitals': [
      'Internal medicine consultation',
      'Diagnosis of chronic diseases',
      'Treatment of infectious diseases',
      'Management of diabetes',
      'Management of hypertension',
      'Mental health treatment',
      'Medication management',
      'Medical monitoring',
      'Health counseling',
      'Referral to surgical or specialty care'
    ],
    'Surgical Hospitals': [
      'Major surgical operations',
      'Minor surgical procedures',
      'Emergency surgery',
      'Trauma care',
      'Pre-surgical assessment',
      'Post-surgical care',
      'Anesthesia services',
      'Operation theater services',
      'Wound care',
      'Surgical follow-up'
    ],
    'Maternal & Child Hospitals': [
      'Antenatal care (ANC)',
      'Delivery services',
      'Cesarean section',
      'Postnatal care',
      'Child health services',
      'Immunization services',
      'Family planning',
      'Neonatal care',
      'Growth monitoring',
      'Nutrition counseling'
    ],
    'Teaching & Referral Hospitals': [
      'Specialized medical services',
      'Referral services from lower facilities',
      'Advanced diagnosis',
      'Complex surgeries',
      'Medical education and training',
      'Internship and residency programs',
      'Research activities',
      'Specialist consultation',
      'Advanced laboratory services',
      'Emergency and critical care'
    ],
    'Clinics & Primary Care Facilities': [
      'Basic medical consultation',
      'Outpatient services',
      'First aid services',
      'Treatment of minor illnesses',
      'Health screening',
      'Maternal health services',
      'Child health services',
      'Vaccination services',
      'Basic laboratory tests',
      'Referral to hospitals'
    ]
  };
  String _pharmacyType = 'Hospital Pharmacy';
  final List<String> _pharmacyTypeOptions = [
    'Hospital Pharmacy',
    'Community (Retail) Pharmacy',
    'Clinical Pharmacy',
    'Industrial Pharmacy',
    'Wholesale / Distribution Pharmacy',
    'Compounding Pharmacy',
    'Regulatory / Public Health Pharmacy'
  ];
  final Map<String, List<String>> _pharmacyServicesByType = {
    'Hospital Pharmacy': [
      'Dispensing prescribed medicines',
      'Inpatient medication supply',
      'Outpatient medication supply',
      'Medication storage and management',
      'Clinical pharmacy services',
      'Drug interaction checking',
      'Patient medication counseling',
      'Emergency drug supply',
      'Inventory control',
      'Support for doctors and nurses'
    ],
    'Community (Retail) Pharmacy': [
      'Dispensing prescription medicines',
      'Selling over-the-counter (OTC) drugs',
      'Patient counseling',
      'Health advice for minor illnesses',
      'Blood pressure checking',
      'Blood sugar testing',
      'First aid supplies',
      'Family planning products',
      'Referral to health facilities',
      'Health education'
    ],
    'Clinical Pharmacy': [
      'Medication therapy management',
      'Drug review and evaluation',
      'Monitoring drug effectiveness',
      'Preventing drug interactions',
      'Adjusting drug doses',
      'Patient counseling',
      'Supporting medical teams',
      'Adverse drug reaction monitoring',
      'Chronic disease medication support',
      'Medication safety services'
    ],
    'Industrial Pharmacy': [
      'Drug manufacturing',
      'Quality control testing',
      'Drug formulation',
      'Packaging and labeling',
      'Research and development',
      'Production planning',
      'Regulatory compliance',
      'Storage of finished products',
      'Distribution preparation',
      'Pharmacovigilance support'
    ],
    'Wholesale / Distribution Pharmacy': [
      'Bulk purchase of medicines',
      'Drug storage and warehousing',
      'Distribution to pharmacies and hospitals',
      'Cold chain management',
      'Inventory management',
      'Order processing',
      'Transportation coordination',
      'Stock monitoring',
      'Quality assurance',
      'Supply chain management'
    ],
    'Compounding Pharmacy': [
      'Preparing customized medicines',
      'Mixing special drug formulas',
      'Pediatric dose preparation',
      'Geriatric dose preparation',
      'Allergy-free medication preparation',
      'Topical preparations (creams, ointments)',
      'Liquid medicine preparation',
      'Patient-specific labeling',
      'Doctor consultation support',
      'Safe packaging'
    ],
    'Regulatory / Public Health Pharmacy': [
      'Drug regulation and control',
      'Drug inspection',
      'Licensing of pharmacies',
      'Quality assurance',
      'Pharmacovigilance',
      'Monitoring illegal drugs',
      'Public health drug programs',
      'Policy implementation',
      'Drug information services',
      'Training and supervision'
    ]
  };
  String _ownership = 'Private';
  final List<String> _hospitalServiceOptions = [];
  final List<String> _pharmacyServiceOptions = [];
  final Set<String> _selectedServices = {};
  final _altPhone = TextEditingController();
  String _opening = '24/7'; // or 'custom'
  final _openingCustom = TextEditingController();
  bool _isEmergency = false;
  double? _locLat;
  double? _locLng;
  final _notes = TextEditingController();
  final _medicineAvailability = TextEditingController();
  bool _twentyFour = false;

  @override
  void dispose() {
    _email.dispose();
    _username.dispose();
    _password.dispose();
    _name.dispose();
    _phone.dispose();
    _confirm.dispose();
    _altPhone.dispose();
    _openingCustom.dispose();
    _notes.dispose();
    _medicineAvailability.dispose();
    super.dispose();
  }

  Future<void> _loginAgent() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      // Call facility login endpoint
      final res = await Api.post('/facilities/login',
          {'username': _username.text.trim(), 'password': _password.text});
      // populate form with returned facility
      setState(() {
        _facilityId = res['_id'] ?? res['id'];
        _name.text = (res['name'] ?? '') as String;
        _email.text = (res['email'] ?? '') as String;
        _phone.text = (res['phone'] ?? '') as String;
        _altPhone.text =
            ((res['altPhone'] is List && (res['altPhone'] as List).isNotEmpty)
                ? (res['altPhone'][0] ?? '')
                : (res['altPhone'] ?? '')) as String;
        _selectedServices.clear();
        if (res['services'] is List) {
          for (var s in (res['services'] as List)) {
            _selectedServices.add(s.toString());
          }
        }
        _facilityType = (res['type'] ?? 'hospital') as String;
        _hospitalType = (res['hospitalType'] ?? _hospitalType) as String;
        _pharmacyType = (res['pharmacyType'] ?? _pharmacyType) as String;
        _opening = (res['openingHours'] ?? _opening) as String;
        _ownership =
            (res['ownership'] ?? res['ownershipType'] ?? _ownership) as String;
        _isEmergency = (res['isEmergency'] ?? false) as bool;
        _twentyFour = (res['twentyFour'] ?? false) as bool;
        _medicineAvailability.text =
            (res['medicineAvailability'] ?? '') as String;
        if (res['location'] != null && res['location']['coordinates'] is List) {
          final coords = res['location']['coordinates'];
          if (coords.length >= 2) {
            _locLng = (coords[0] as num).toDouble();
            _locLat = (coords[1] as num).toDouble();
          }
        }
        _message = 'Facility loaded';
      });
      // persist agent id & type for drawer/profile
      if (_facilityId != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('agentId', _facilityId!);
        await prefs.setString('agentFacilityType', _facilityType);
      }
      // switch to form view for editing
      setState(() => _mode = 'form');
    } catch (e) {
      setState(() {
        _message = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _updateAgent() async {
    if (_facilityId == null) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _message = null;
    });

    // Ensure at least one service selected for hospital or pharmacy
    if ((_facilityType == 'hospital' || _facilityType == 'pharmacy') &&
        _selectedServices.isEmpty) {
      setState(() {
        _loading = false;
        _message =
            'Please select at least one service for the selected facility type.';
      });
      return;
    }

    try {
      final payload = <String, dynamic>{
        'name': _name.text.trim(),
        'type': _facilityType,
        'hospitalType': _facilityType == 'hospital' ? _hospitalType : null,
        'pharmacyType': _facilityType == 'pharmacy' ? _pharmacyType : null,
        'ownership': _ownership.toString().toLowerCase(),
        'services': _selectedServices.toList(),
        'phone': _phone.text.trim(),
        'altPhone': _altPhone.text.trim(),
        'email': _email.text.trim(),
        'openingHours':
            _opening == '24/7' ? '24/7' : _openingCustom.text.trim(),
        'isEmergency': _isEmergency,
        'notes': _notes.text.trim(),
      };
      if (_facilityType == 'pharmacy') {
        payload['twentyFour'] = _twentyFour;
        payload['medicineAvailability'] = _medicineAvailability.text.trim();
      }
      if (_locLat != null && _locLng != null) {
        payload['location'] = {
          'type': 'Point',
          'coordinates': [_locLng, _locLat]
        };
      }
      // include password if set
      if (_password.text.isNotEmpty) payload['password'] = _password.text;

      final res = await Api.put('/facilities/$_facilityId', payload);
      setState(() {
        _message = 'Facility updated';
      });
      // update persisted info
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('agentId', _facilityId!);
      await prefs.setString('agentFacilityType', _facilityType);
    } catch (e) {
      setState(() {
        _message = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _registerAgent() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _message = null;
    });

    // Ensure at least one service selected for hospital or pharmacy
    if ((_facilityType == 'hospital' || _facilityType == 'pharmacy') &&
        _selectedServices.isEmpty) {
      setState(() {
        _loading = false;
        _message =
            'Please select at least one service for the selected facility type.';
      });
      return;
    }

    try {
      // Build facility payload and post to backend
      final payload = <String, dynamic>{
        'name': _name.text.trim(),
        'type': _facilityType,
        'hospitalType': _facilityType == 'hospital' ? _hospitalType : null,
        'pharmacyType': _facilityType == 'pharmacy' ? _pharmacyType : null,
        'ownership': _ownership.toString().toLowerCase(),
        'services': _selectedServices.toList(),
        'phone': _phone.text.trim(),
        'altPhone': _altPhone.text.trim(),
        'email': _email.text.trim(),
        'openingHours':
            _opening == '24/7' ? '24/7' : _openingCustom.text.trim(),
        'isEmergency': _isEmergency,
        'notes': _notes.text.trim(),
      };
      // include account credentials if provided
      if (_username.text.trim().isNotEmpty && _password.text.isNotEmpty) {
        payload['username'] = _username.text.trim();
        payload['password'] = _password.text;
      }
      if (_facilityType == 'pharmacy') {
        payload['twentyFour'] = _twentyFour;
        payload['medicineAvailability'] = _medicineAvailability.text.trim();
      }
      if (_locLat != null && _locLng != null) {
        payload['location'] = {
          'type': 'Point',
          'coordinates': [_locLng, _locLat]
        };
      }

      final res = await Api.post('/facilities', payload);
      final facilityId = res['_id'] ?? res['id'];
      if (facilityId != null) {
        // store agent id locally so drawer can show agent icon
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('agentId', facilityId.toString());
        // also store facility type for UI (hospital | pharmacy)
        await prefs.setString('agentFacilityType', _facilityType);
      }
      setState(() {
        _message = 'Agent registration successful.';
      });
      if (mounted) {
        await showDialog(
            context: context,
            builder: (_) {
              return AlertDialog(
                title: const Text('Agent registered'),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Agent ID: ${facilityId ?? 'unknown'}'),
                    const SizedBox(height: 8),
                    SelectableText('${facilityId ?? ''}'),
                  ],
                ),
                actions: [
                  TextButton(
                      onPressed: () async {
                        if (facilityId != null) {
                          await Clipboard.setData(
                              ClipboardData(text: facilityId.toString()));
                        }
                        Navigator.of(context).pop();
                      },
                      child: const Text('Copy ID')),
                  TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('OK'))
                ],
              );
            });
      }
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      setState(() {
        _message = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _pickLocation() async {
    try {
      final status = await Geolocator.checkPermission();
      if (status == LocationPermission.denied) {
        await Geolocator.requestPermission();
      }
      final p = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);
      setState(() {
        _locLat = p.latitude;
        _locLng = p.longitude;
      });
    } catch (e) {
      setState(() {
        _message = 'Failed to get location: ${e.toString()}';
      });
    }
  }

  Widget _choiceView() {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ElevatedButton(
            onPressed: () => setState(() => _mode = 'form'),
            child: const Text('New Agent')),
        const SizedBox(height: 12),
        OutlinedButton(
            onPressed: () => setState(() => _mode = 'login'),
            child: const Text('Existing Agent')),
      ],
    );
  }

  Widget _formView() {
    if (_mode == 'login') {
      return Form(
        key: _formKey,
        child: Column(
          children: [
            TextFormField(
              controller: _username,
              decoration: const InputDecoration(labelText: 'Username'),
              validator: (v) =>
                  v != null && v.trim().isNotEmpty ? null : 'Enter username',
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _password,
              decoration: const InputDecoration(labelText: 'Password'),
              obscureText: true,
              validator: (v) =>
                  v != null && v.length >= 6 ? null : 'Min 6 chars',
            ),
            const SizedBox(height: 12),
            ElevatedButton(
                onPressed: _loading ? null : _loginAgent,
                child: _loading
                    ? const CircularProgressIndicator()
                    : const Text('Login')),
            const SizedBox(height: 8),
            TextButton(
                onPressed: () => setState(() => _mode = 'choice'),
                child: const Text('Back')),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(_message!, style: const TextStyle(color: Colors.red)),
            ]
          ],
        ),
      );
    }

    // Default to facility registration form for 'form' mode
    return Form(
      key: _formKey,
      child: Column(
        children: [
          if (_facilityId != null) ...[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.badge, size: 18),
                const SizedBox(width: 8),
                Text('Agent ID: $_facilityId'),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Row(children: [
            const Text('Facility type:'),
            const SizedBox(width: 12),
            ChoiceChip(
                label: const Text('Hospital'),
                selected: _facilityType == 'hospital',
                onSelected: (_) => setState(() => _facilityType = 'hospital')),
            const SizedBox(width: 8),
            ChoiceChip(
                label: const Text('Pharmacy'),
                selected: _facilityType == 'pharmacy',
                onSelected: (_) => setState(() => _facilityType = 'pharmacy')),
          ]),
          const SizedBox(height: 8),
          // account fields for agent
          TextFormField(
            controller: _username,
            decoration: const InputDecoration(labelText: 'Username'),
            validator: (v) =>
                v != null && v.trim().length >= 3 ? null : 'Enter username',
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _password,
            decoration: const InputDecoration(labelText: 'Password'),
            obscureText: true,
            validator: (v) {
              if (_facilityId != null) {
                return null; // password optional when updating
              }
              return v != null && v.length >= 6 ? null : 'Min 6 chars';
            },
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _confirm,
            decoration: const InputDecoration(labelText: 'Confirm password'),
            obscureText: true,
            validator: (v) {
              if (_password.text.isEmpty) return null;
              return v != null && v == _password.text
                  ? null
                  : 'Passwords do not match';
            },
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(labelText: 'Facility name'),
            validator: (v) => v != null && v.trim().length >= 3
                ? null
                : 'Enter facility name',
          ),
          const SizedBox(height: 8),
          if (_facilityType == 'hospital')
            DropdownButtonFormField<String>(
                initialValue: _hospitalType,
                items: (_hospitalTypeOptions.contains(_hospitalType)
                        ? _hospitalTypeOptions
                        : [..._hospitalTypeOptions, _hospitalType])
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() {
                      _hospitalType = v ?? 'General Hospitals';
                      final avail =
                          _hospitalServicesByType[_hospitalType] ?? [];
                      _selectedServices.removeWhere((s) => !avail.contains(s));
                    }),
                decoration: const InputDecoration(labelText: 'Hospital type')),
          if (_facilityType == 'pharmacy')
            DropdownButtonFormField<String>(
                initialValue: _pharmacyType,
                items: (_pharmacyTypeOptions.contains(_pharmacyType)
                        ? _pharmacyTypeOptions
                        : [..._pharmacyTypeOptions, _pharmacyType])
                    .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                    .toList(),
                onChanged: (v) => setState(() {
                      _pharmacyType = v ?? 'Hospital Pharmacy';
                      final avail =
                          _pharmacyServicesByType[_pharmacyType] ?? [];
                      _selectedServices.removeWhere((s) => !avail.contains(s));
                    }),
                decoration: const InputDecoration(labelText: 'Pharmacy type')),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Ownership:'),
            const SizedBox(width: 12),
            ChoiceChip(
                label: const Text('Private'),
                selected: _ownership.toLowerCase() == 'private',
                onSelected: (_) => setState(() => _ownership = 'Private')),
            const SizedBox(width: 8),
            ChoiceChip(
                label: const Text('Public'),
                selected: _ownership.toLowerCase() == 'public',
                onSelected: (_) => setState(() => _ownership = 'Public')),
          ]),
          const SizedBox(height: 8),
          const Align(alignment: Alignment.centerLeft, child: Text('Services')),
          Wrap(
            spacing: 6,
            children: ((_facilityType == 'hospital')
                    ? (_hospitalServicesByType[_hospitalType] ?? [])
                    : (_pharmacyServicesByType[_pharmacyType] ?? []))
                .map((s) {
              final selected = _selectedServices.contains(s);
              return FilterChip(
                label: Text(s),
                selected: selected,
                onSelected: (v) => setState(() =>
                    v ? _selectedServices.add(s) : _selectedServices.remove(s)),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _phone,
            decoration: const InputDecoration(labelText: 'Contact phone'),
            validator: (v) =>
                v != null && v.trim().isNotEmpty ? null : 'Enter contact phone',
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _altPhone,
            decoration:
                const InputDecoration(labelText: 'Additional phone (optional)'),
          ),
          const SizedBox(height: 8),
          if (_facilityType == 'pharmacy') ...[
            Row(children: [
              const Text('24-hour service:'),
              const SizedBox(width: 12),
              Switch(
                  value: _twentyFour,
                  onChanged: (v) => setState(() => _twentyFour = v))
            ]),
            const SizedBox(height: 8),
            TextFormField(
              controller: _medicineAvailability,
              decoration: const InputDecoration(
                  labelText: 'Medicine availability (optional)'),
            ),
          ],
          const SizedBox(height: 8),
          TextFormField(
            controller: _email,
            decoration: const InputDecoration(labelText: 'Email (optional)'),
          ),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Opening hours:'),
            const SizedBox(width: 12),
            ChoiceChip(
                label: const Text('24/7'),
                selected: _opening == '24/7',
                onSelected: (_) => setState(() => _opening = '24/7')),
            const SizedBox(width: 8),
            ChoiceChip(
                label: const Text('Custom'),
                selected: _opening == 'custom',
                onSelected: (_) => setState(() => _opening = 'custom')),
          ]),
          if (_opening == 'custom')
            TextFormField(
              controller: _openingCustom,
              decoration:
                  const InputDecoration(labelText: 'Custom opening hours'),
            ),
          const SizedBox(height: 8),
          Row(children: [
            const Text('Emergency available:'),
            const SizedBox(width: 12),
            Switch(
                value: _isEmergency,
                onChanged: (v) => setState(() => _isEmergency = v))
          ]),
          const SizedBox(height: 8),
          Row(children: [
            ElevatedButton(
                onPressed: _pickLocation, child: const Text('Share Location')),
            const SizedBox(width: 12),
            if (_locLat != null)
              Text(
                  'Lat: ${_locLat!.toStringAsFixed(4)}, Lng: ${_locLng!.toStringAsFixed(4)}')
          ]),
          const SizedBox(height: 8),
          TextFormField(
            controller: _notes,
            decoration:
                const InputDecoration(labelText: 'Additional notes (optional)'),
            maxLines: 3,
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: ElevatedButton(
                onPressed: _loading
                    ? null
                    : (_facilityId != null ? _updateAgent : _registerAgent),
                child: _loading
                    ? const CircularProgressIndicator()
                    : Text(_facilityId != null
                        ? 'Save changes'
                        : 'Register Facility'),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextButton(
              onPressed: () => setState(() => _mode = 'choice'),
              child: const Text('Back')),
          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(_message!, style: const TextStyle(color: Colors.green)),
          ]
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Agent')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: SingleChildScrollView(
            child: SizedBox(
              width: 420,
              child: _mode == 'choice' ? _choiceView() : _formView(),
            ),
          ),
        ),
      ),
    );
  }
}
