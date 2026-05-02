import 'dart:async';
import 'package:flutter/material.dart';
import '../services/auth.dart';
import '../services/api.dart';
import 'reset_password.dart';
import 'package:flutter/services.dart';

// Auth forms are used as full pages. Navigation should use named routes
// (`/login`, `/register`) to open full-screen auth flows.

class LoginForm extends StatefulWidget {
  const LoginForm({super.key});

  @override
  State<LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<LoginForm> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  Timer? _emailTimer;
  bool _emailChecking = false;
  bool? _emailExists;
  String? _emailNote;
  bool _loading = false;
  final AuthService _auth = AuthService.instance;
  String? _error;
  bool _passwordVisible = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      await _auth.login(_email.text.trim(), _password.text.trim());
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      setState(() => _error = msg);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _emailTimer?.cancel();
    _email.removeListener(_onEmailChanged);
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _onEmailChanged() {
    _emailTimer?.cancel();
    final val = _email.text.trim();
    if (val.isEmpty || !val.contains('@')) {
      setState(() {
        _emailExists = null;
        _emailNote = null;
        _emailChecking = false;
      });
      return;
    }
    _emailTimer = Timer(const Duration(milliseconds: 500), () async {
      setState(() {
        _emailChecking = true;
        _emailExists = null;
        _emailNote = null;
      });
      try {
        final res = await Api.get('/users/check', params: {'email': val});
        final exists = res['exists'] == true;
        String? note;
        if (exists) {
          if (res['telegramLinked'] == true) {
            final uname = res['telegramUsername'] ?? '';
            note = uname != ''
                ? 'Registered; Telegram linked: @$uname'
                : 'Registered; Telegram linked';
          } else {
            note = 'Registered';
          }
        }
        if (mounted) {
          setState(() {
            _emailExists = exists;
            _emailNote = note;
            _emailChecking = false;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _emailExists = null;
            _emailNote = null;
            _emailChecking = false;
          });
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inputFill =
        theme.colorScheme.onSurface.withAlpha((0.03 * 255).toInt());

    final bool isCredentialError = _error != null &&
        (_error!.toLowerCase().contains('invalid credentials') ||
            _error!.toLowerCase().contains('wrong password'));

    return Form(
      key: _form,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (isCredentialError)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              border: Border.all(color: Colors.red.shade200),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.error, color: Colors.red, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Invalid credentials or wrong password',
                    style: const TextStyle(
                        color: Colors.red, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        TextFormField(
            controller: _email,
            decoration: InputDecoration(
              labelText: 'Email',
              filled: true,
              fillColor: inputFill,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none),
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: Center(
                    child: _emailChecking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : (_emailExists == true
                            ? const Icon(Icons.check_circle,
                                color: Colors.green, size: 18)
                            : (_emailExists == false
                                ? const Icon(Icons.cancel,
                                    color: Colors.red, size: 18)
                                : const SizedBox.shrink())),
                  ),
                ),
              ),
            ),
            validator: (v) =>
                v != null && v.contains('@') ? null : 'Enter a valid email'),
        // Attach listener after controller created
        Builder(builder: (ctx) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _email.removeListener(_onEmailChanged);
            _email.addListener(_onEmailChanged);
          });
          return const SizedBox.shrink();
        }),
        const SizedBox(height: 6),
        if (_emailChecking)
          const Row(children: [
            SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 8),
            Text('Checking email...')
          ])
        else if (_emailExists == true)
          Row(children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 16),
            const SizedBox(width: 8),
            Expanded(
                child: Text(_emailNote ?? 'Email registered',
                    style: const TextStyle(color: Colors.green)))
          ])
        else if (_emailExists == false)
          const Row(children: [
            Icon(Icons.error, color: Colors.red, size: 16),
            SizedBox(width: 8),
            Expanded(
                child: Text('Email not registered',
                    style: TextStyle(color: Colors.red)))
          ]),
        const SizedBox(height: 12),
        TextFormField(
            controller: _password,
            decoration: InputDecoration(
              labelText: 'Password',
              filled: true,
              fillColor: inputFill,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none),
              suffixIcon: IconButton(
                icon: Icon(
                    _passwordVisible ? Icons.visibility : Icons.visibility_off),
                onPressed: () {
                  setState(() {
                    _passwordVisible = !_passwordVisible;
                  });
                },
              ),
            ),
            obscureText: !_passwordVisible,
            validator: (v) =>
                v != null && v.length >= 6 ? null : 'Min 6 chars'),
        const SizedBox(height: 20),
        ElevatedButton(
            style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Login')),
        if (_error != null && !isCredentialError) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
        if (isCredentialError)
          TextButton(
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.primary),
            onPressed: _loading
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) =>
                        ResetPasswordPage(initialEmail: _email.text.trim()))),
            child: const Text('Forgot password?'),
          ),
        const SizedBox(height: 8),
        TextButton(
          style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.primary,
              textStyle: const TextStyle(fontWeight: FontWeight.w600)),
          onPressed: _loading
              ? null
              : () {
                  // replace login page with register page
                  Navigator.of(context).pushReplacementNamed('/register');
                },
          child: const Text('Don\'t have an account? Sign up'),
        ),
      ]),
    );
  }
}

class RegisterForm extends StatefulWidget {
  const RegisterForm({super.key});

  @override
  State<RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<RegisterForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _phone = TextEditingController();
  String? _selectedCountryCode = '+251';
  bool _loading = false;
  final AuthService _auth = AuthService.instance;
  String? _error;

  // Email checking fields
  Timer? _emailTimer;
  bool _emailChecking = false;
  bool? _emailExists;
  String? _emailNote;

  void _onEmailChanged() {
    _emailTimer?.cancel();
    final val = _email.text.trim();
    if (val.isEmpty || !val.contains('@')) {
      setState(() {
        _emailExists = null;
        _emailNote = null;
        _emailChecking = false;
      });
      return;
    }
    _emailTimer = Timer(const Duration(milliseconds: 500), () async {
      setState(() {
        _emailChecking = true;
        _emailExists = null;
        _emailNote = null;
      });
      try {
        final res = await Api.get('/users/check', params: {'email': val});
        final exists = res['exists'] == true;
        String? note;
        if (exists) {
          if (res['telegramLinked'] == true) {
            final uname = res['telegramUsername'] ?? '';
            note = uname != ''
                ? 'Registered; Telegram linked: @$uname'
                : 'Registered; Telegram linked';
          } else {
            note = 'Registered';
          }
        }
        if (mounted) {
          setState(() {
            _emailExists = exists;
            _emailNote = note;
            _emailChecking = false;
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _emailExists = null;
            _emailNote = null;
            _emailChecking = false;
          });
        }
      }
    });
  }

  @override
  void dispose() {
    _emailTimer?.cancel();
    _email.removeListener(_onEmailChanged);
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _name.dispose();
    _age.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      String normalizePhone(String? raw) {
        if (raw == null) return '';
        var p = raw.trim();
        p = p.replaceAll(RegExp(r'[^0-9+]'), '');
        if (p.startsWith('0') && p.length == 10) return '+251${p.substring(1)}';
        if (p.startsWith('9') && p.length == 9) return '+251$p';
        return p;
      }

      final normalized = normalizePhone(_phone.text.trim());

      await _auth.register({
        'fullName': _name.text.trim(),
        'age': int.tryParse(_age.text.trim()) ?? 0,
        'email': _email.text.trim(),
        'password': _password.text.trim(),
        'phone': normalized,
      });
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceFirst('Exception: ', '');
        setState(() => _error = msg);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inputFill =
        theme.colorScheme.onSurface.withAlpha((0.03 * 255).toInt());

    return Form(
      key: _form,
      child: ListView(shrinkWrap: true, children: [
        TextFormField(
            controller: _name,
            decoration: InputDecoration(
                labelText: 'Full name',
                filled: true,
                fillColor: inputFill,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none)),
            validator: (v) =>
                v != null && v.trim().length >= 2 ? null : 'Enter name'),
        const SizedBox(height: 12),
        TextFormField(
            controller: _age,
            decoration: InputDecoration(
                labelText: 'Age',
                filled: true,
                fillColor: inputFill,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none)),
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
            ],
            validator: (v) {
              if (v == null || v.isEmpty) return 'Enter age';
              final n = int.tryParse(v);
              if (n == null) return 'Enter a valid number';
              if (n < 10 || n > 100) return 'Age must be between 10 and 100';
              return null;
            }),
        const SizedBox(height: 12),
        TextFormField(
            controller: _email,
            decoration: InputDecoration(
              labelText: 'Email',
              filled: true,
              fillColor: inputFill,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none),
              suffixIcon: Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: Center(
                    child: _emailChecking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : (_emailExists == true
                            ? const Icon(Icons.check_circle,
                                color: Colors.green, size: 18)
                            : (_emailExists == false
                                ? const Icon(Icons.cancel,
                                    color: Colors.red, size: 18)
                                : const SizedBox.shrink())),
                  ),
                ),
              ),
            ),
            validator: (v) =>
                v != null && v.contains('@') ? null : 'Enter a valid email'),
        Builder(builder: (ctx) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _email.removeListener(_onEmailChanged);
            _email.addListener(_onEmailChanged);
          });
          return const SizedBox.shrink();
        }),
        const SizedBox(height: 6),
        if (_emailChecking)
          const Row(children: [
            SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 8),
            Text('Checking email...')
          ])
        else if (_emailExists == true)
          Row(children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 16),
            const SizedBox(width: 8),
            Expanded(
                child: Text(_emailNote ?? 'Email registered',
                    style: const TextStyle(color: Colors.green)))
          ])
        else if (_emailExists == false)
          const Row(children: [
            Icon(Icons.error, color: Colors.red, size: 16),
            SizedBox(width: 8),
            Expanded(
                child: Text('Email not registered',
                    style: TextStyle(color: Colors.red)))
          ]),
        const SizedBox(height: 12),
        StatefulBuilder(
          builder: (context, setState) {
            String passwordStrength = '';
            Color strengthColor = Colors.red;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextFormField(
                  controller: _password,
                  decoration: InputDecoration(
                      labelText: 'Password',
                      filled: true,
                      fillColor: inputFill,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none)),
                  obscureText: true,
                  onChanged: (v) {
                    final hasUpper = RegExp(r'[A-Z]').hasMatch(v);
                    final hasLower = RegExp(r'[a-z]').hasMatch(v);
                    final hasDigit = RegExp(r'\d').hasMatch(v);
                    final hasSpecial = RegExp(r'[!@#\$&*~]').hasMatch(v);
                    if (v.length >= 12 &&
                        hasUpper &&
                        hasLower &&
                        hasDigit &&
                        hasSpecial) {
                      passwordStrength = 'Strong';
                      strengthColor = Colors.green;
                    } else if (v.length >= 8 &&
                        hasUpper &&
                        hasLower &&
                        hasDigit) {
                      passwordStrength = 'Medium';
                      strengthColor = Colors.orange;
                    } else if (v.length >= 6) {
                      passwordStrength = 'Weak';
                      strengthColor = Colors.red;
                    } else {
                      passwordStrength = '';
                      strengthColor = Colors.red;
                    }
                    setState(() {});
                  },
                  validator: (v) {
                    if (v == null || v.length < 8) {
                      return 'Minimum 8 characters';
                    }
                    final hasUpper = RegExp(r'[A-Z]').hasMatch(v);
                    final hasLower = RegExp(r'[a-z]').hasMatch(v);
                    final hasDigit = RegExp(r'\d').hasMatch(v);
                    final hasSpecial = RegExp(r'[!@#\\$&*~]').hasMatch(v);
                    if (!hasUpper) {
                      return 'Include at least one uppercase letter';
                    }
                    if (!hasLower) {
                      return 'Include at least one lowercase letter';
                    }
                    if (!hasDigit) {
                      return 'Include at least one number';
                    }
                    if (!hasSpecial) {
                      return 'Include at least one special character (!@#\$&*~)';
                    }
                    return null;
                  },
                ),
                if (passwordStrength.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4, left: 4),
                    child: Text(
                      'Password strength: '
                      '$passwordStrength',
                      style: TextStyle(color: strengthColor, fontSize: 13),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
            controller: _confirm,
            decoration: InputDecoration(
                labelText: 'Confirm password',
                filled: true,
                fillColor: inputFill,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none)),
            obscureText: true,
            validator: (v) => v != null && v == _password.text
                ? null
                : 'Passwords do not match'),
        const SizedBox(height: 12),
        Row(
          children: [
            DropdownButton<String>(
              value: _selectedCountryCode ?? '+251',
              items: [
                DropdownMenuItem(value: '+251', child: Text('🇪🇹 +251')),
                DropdownMenuItem(value: '+1', child: Text('🇺🇸 +1')),
                DropdownMenuItem(value: '+44', child: Text('🇬🇧 +44')),
                DropdownMenuItem(value: '+91', child: Text('🇮🇳 +91')),
              ],
              onChanged: (v) {
                setState(() => _selectedCountryCode = v);
              },
            ),
            Expanded(
              child: TextFormField(
                controller: _phone,
                decoration: InputDecoration(
                    labelText: 'Phone number',
                    filled: true,
                    fillColor: inputFill,
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none)),
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9+]')),
                ],
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Enter phone number';
                  }
                  if (RegExp(r'[A-Za-z]').hasMatch(v)) {
                    return 'Letters are not allowed in phone number';
                  }
                  if (v.length < 9) {
                    return 'Enter a valid phone number';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        ElevatedButton(
            style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10))),
            onPressed: _loading ? null : _submit,
            child: _loading
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Register')),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: const TextStyle(color: Colors.red)),
        ],
        const SizedBox(height: 8),
        TextButton(
          style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.primary,
              textStyle: const TextStyle(fontWeight: FontWeight.w600)),
          onPressed: _loading
              ? null
              : () {
                  // replace register page with login page
                  Navigator.of(context).pushReplacementNamed('/login');
                },
          child: const Text('Already have an account? Sign in'),
        ),
      ]),
    );
  }
}
