import 'package:flutter/material.dart';
import 'auth_forms.dart';

class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register')),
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
                  Icon(Icons.person_add,
                      size: 48, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 12),
                  const Text('Create a new account',
                      style: TextStyle(fontSize: 18)),
                  const SizedBox(height: 12),
                  const RegisterForm(),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
