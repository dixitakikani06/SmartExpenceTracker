import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../widgets/busy_button.dart';
import '../auth/auth_controller.dart';
import 'profile_avatar.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final AuthController _auth = context.read<AuthController>();
  late final _name = TextEditingController(text: _auth.user?.fullName ?? '');
  late final _email = TextEditingController(text: _auth.user?.email ?? '');
  late final _country = TextEditingController(text: _auth.user?.country ?? '');
  bool _busy = false;
  bool _canUseBiometrics = false;

  @override
  void initState() {
    super.initState();
    _auth.canUseBiometrics().then((v) {
      if (mounted) setState(() => _canUseBiometrics = v);
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _country.dispose();
    super.dispose();
  }

  /// Runs [action] with the page disabled, then shows the message it returns or its error.
  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } on ApiException catch (e) {
      message = e.message;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    String? orNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    await _run(() async {
      await _auth.updateProfile(fullName: _name.text.trim(), email: orNull(_email), country: orNull(_country));
      return 'Profile saved.';
    });
  }

  Future<void> _changePhoto() => _run(() async {
        final XFile? picked;
        try {
          picked = await ImagePicker().pickImage(
            source: ImageSource.gallery,
            maxWidth: 1024,
            maxHeight: 1024,
            imageQuality: 85,
          );
        } on PlatformException {
          return 'Could not open your photos.';
        }
        if (picked == null) return null;
        await _auth.uploadPhoto(await picked.readAsBytes());
        return 'Photo updated.';
      });

  Future<void> _setBiometric(bool on) => _run(() async =>
      await _auth.setBiometric(on) ?? (on ? 'Fingerprint or face unlock is on.' : 'Fingerprint or face unlock is off.'));

  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text('Your expenses stay saved. You will need a new code to sign in again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Sign out')),
        ],
      ),
    );
    if (ok == true) await _auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink(); // signing out

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(child: ProfileAvatar(user, radius: 44)),
            Center(child: TextButton(onPressed: _busy ? null : _changePhoto, child: const Text('Change photo'))),
            const SizedBox(height: 8),
            TextFormField(
              controller: _name,
              maxLength: 100,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Full name', border: OutlineInputBorder(), counterText: ''),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your name' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              maxLength: 254,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email (optional)', border: OutlineInputBorder(), counterText: ''),
              validator: (v) {
                final s = v?.trim() ?? '';
                return s.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch(s) ? null : 'Enter a valid email';
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _country,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Country (optional)', border: OutlineInputBorder(), counterText: ''),
            ),
            const SizedBox(height: 16),
            TextFormField(
              initialValue: user.phoneNumber,
              enabled: false,
              decoration: const InputDecoration(
                labelText: 'Mobile number',
                helperText: 'You sign in with this number, so it cannot be changed here',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            BusyButton(label: 'Save', busy: _busy, onPressed: _save),
            const Divider(height: 40),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.fingerprint),
              title: const Text('Unlock with fingerprint or face'),
              subtitle: Text(_canUseBiometrics || auth.biometricOn
                  ? 'Asked each time you open the app'
                  : 'Set up a fingerprint or face in your phone settings first'),
              value: auth.biometricOn,
              onChanged: _busy || !(_canUseBiometrics || auth.biometricOn) ? null : _setBiometric,
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: _busy ? null : _signOut,
            ),
          ],
        ),
      ),
    );
  }
}
