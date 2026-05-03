import 'package:flutter/material.dart';
import 'auth_forms.dart';
import '../tailwind.dart';

class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Register', style: AppTailwind.heading2),
        backgroundColor: AppTailwind.primaryBlue,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Card(
            elevation: 4,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppTailwind.radiusMedium),
            ),
            child: Padding(
              padding: EdgeInsets.all(AppTailwind.spacing6),
              child: SingleChildScrollView(
                padding: EdgeInsets.zero,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.person_add,
                      size: 48, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: AppTailwind.spacing3),
                  const Text('Create a new account',
                      style: AppTailwind.heading1),
                  const SizedBox(height: AppTailwind.spacing3),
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
