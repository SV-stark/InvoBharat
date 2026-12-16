import 'package:gap/gap.dart';
import 'package:material_ui/material_ui.dart';

import 'package:invobharat/services/email_service.dart';

class MaterialEmailTab extends StatefulWidget {
  const MaterialEmailTab({super.key});

  @override
  State<MaterialEmailTab> createState() => _MaterialEmailTabState();
}

class _MaterialEmailTabState extends State<MaterialEmailTab> {
  final _formKey = GlobalKey<FormState>();
  final _hostController = TextEditingController();
  final _portController = TextEditingController();
  final _emailController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSecure = true;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = await EmailService.getSettingsStatic();
    if (settings != null && mounted) {
      setState(() {
        _hostController.text = settings.smtpHost;
        _portController.text = settings.smtpPort.toString();
        _emailController.text = settings.email;
        _usernameController.text = settings.username;
        _passwordController.text = settings.password ?? '';
        _isSecure = settings.isSecure;
      });
    }
  }

  Future<void> _saveSettings() async {
    if (_formKey.currentState!.validate()) {
      if (!_isSecure) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (final ctx) => AlertDialog(
            title: const Text("Insecure SMTP Connection Warning"),
            content: const Text(
              "You have disabled SSL/TLS. Your email credentials and messages will be sent in cleartext without encryption. Are you sure you want to proceed?",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text("Cancel"),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.orange),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text("Proceed Anyway"),
              ),
            ],
          ),
        );
        if (proceed != true) return;
      }

      final settings = EmailSettings(
        smtpHost: _hostController.text.trim(),
        smtpPort: int.tryParse(_portController.text.trim()) ?? 587,
        email: _emailController.text.trim(),
        username: _usernameController.text.trim(),
        password: _passwordController.text.trim(),
        isSecure: _isSecure,
      );

      await EmailService.saveSettingsStatic(settings);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Email Settings Saved")));
      }
    }
  }

  @override
  void dispose() {
    _hostController.dispose();
    _portController.dispose();
    _emailController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(final BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "SMTP Configuration",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const Gap(8),
            const Text(
              "Configure your email provider to send invoices directly from the app.",
            ),
            const Gap(24),
            TextFormField(
              controller: _hostController,
              decoration: const InputDecoration(
                labelText: "SMTP Host",
                hintText: "e.g. smtp.gmail.com",
              ),
              validator: (final v) =>
                  v == null || v.isEmpty ? "Host is required" : null,
            ),
            const Gap(16),
            TextFormField(
              controller: _portController,
              decoration: const InputDecoration(
                labelText: "SMTP Port",
                hintText: "e.g. 587 or 465",
              ),
              keyboardType: TextInputType.number,
              validator: (final v) =>
                  v == null || v.isEmpty ? "Port is required" : null,
            ),
            const Gap(16),
            CheckboxListTile(
              title: const Text("Use SSL/TLS (Secure)"),
              value: _isSecure,
              onChanged: (final v) => setState(() => _isSecure = v!),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
            ),
            const Gap(16),
            TextFormField(
              controller: _emailController,
              decoration: const InputDecoration(
                labelText: "Sender Email",
                hintText: "you@example.com",
              ),
              validator: (final v) =>
                  v == null || v.isEmpty ? "Email is required" : null,
            ),
            const Gap(16),
            TextFormField(
              controller: _usernameController,
              decoration: const InputDecoration(
                labelText: "Username",
                hintText: "Often same as email",
              ),
              validator: (final v) =>
                  v == null || v.isEmpty ? "Username is required" : null,
            ),
            const Gap(16),
            TextFormField(
              controller: _passwordController,
              decoration: InputDecoration(
                labelText: "Password",
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
              obscureText: _obscurePassword,
            ),
            const Gap(32),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _saveSettings,
                icon: const Icon(Icons.save),
                label: const Text("Save Configuration"),
              ),
            ),
            const Gap(16),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () async {
                  await EmailService.clearSettingsStatic();
                  await _loadSettings();
                },
                child: const Text("Clear Settings"),
              ),
            ),
            const Gap(64),
          ],
        ),
      ),
    );
  }
}
