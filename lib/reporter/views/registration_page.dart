import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/reporter_repository.dart';
import '../view_models/registration_view_model.dart';
import '../widgets/reporter_design.dart';

class RegistrationPage extends StatefulWidget {
  const RegistrationPage({
    super.key,
    required this.accounts,
    required this.initialEmail,
  });
  final ReporterAccountActions accounts;
  final String initialEmail;

  @override
  State<RegistrationPage> createState() => _RegistrationPageState();
}

class _RegistrationPageState extends State<RegistrationPage> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => RegistrationViewModel(widget.accounts),
    child: Consumer<RegistrationViewModel>(
      builder: (context, model, _) => PopScope(
        canPop: !model.sending,
        child: Scaffold(
          appBar: reporterHeader(
            'Create account',
            'Register with your campus email',
            onBack: model.sending ? null : () => Navigator.pop(context),
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    AutofillGroup(
                      child: Column(
                        spacing: 16,
                        children: [
                          ReporterField(
                            'Campus email',
                            TextField(
                              enabled: !model.sending,
                              controller: _email,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.newUsername],
                            ),
                          ),
                          ReporterField(
                            'Password',
                            TextField(
                              enabled: !model.sending,
                              controller: _password,
                              obscureText: true,
                              autofillHints: const [AutofillHints.newPassword],
                            ),
                          ),
                          ReporterField(
                            'Confirm password',
                            TextField(
                              enabled: !model.sending,
                              controller: _confirmation,
                              obscureText: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Your campus administrator must enable your reporter profile before you can sign in.',
                      style: reporterCaption,
                    ),
                    if (model.error case final error?) ...[
                      const SizedBox(height: 12),
                      Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: model.sending
                          ? null
                          : () async {
                              final saved = await model.register(
                                _email.text,
                                _password.text,
                                _confirmation.text,
                              );
                              if (context.mounted && saved) {
                                Navigator.pop(context, true);
                              }
                            },
                      child: Text(model.sending ? 'Registering…' : 'Register'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
