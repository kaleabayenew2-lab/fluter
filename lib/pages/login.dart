import 'package:flutter/material.dart';
import 'auth_forms.dart';

class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Card(
            elevation: 4,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SingleChildScrollView(
                padding: EdgeInsets.zero,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.login,
                      size: 48, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 12),
                  const Text('Sign in to continue',
                      style: TextStyle(fontSize: 18)),
                  const SizedBox(height: 12),
                  const LoginForm(),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
