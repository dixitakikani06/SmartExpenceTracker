import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../ui/app_colors.dart';
import '../../ui/responsive.dart';
import '../../ui/widgets/buttons.dart';
import '../../ui/widgets/surfaces.dart';
import '../auth/auth_controller.dart';
import 'profile_avatar.dart';

/// Photo, name, email and country (Figma "09 · Edit profile").
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final AuthController _auth = context.read<AuthController>();
  late final _name = TextEditingController(text: _auth.user?.fullName ?? '');
  late final _email = TextEditingController(text: _auth.user?.email ?? '');
  late final _country = TextEditingController(text: _auth.user?.country ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _country.dispose();
    super.dispose();
  }

  /// Runs [action] with the page disabled, then shows the message it returns or its error.
  Future<bool> _run(Future<String?> Function() action) async {
    if (_busy) return false;
    setState(() => _busy = true);
    String? message;
    var ok = false;
    try {
      message = await action();
      ok = true;
    } on ApiException catch (e) {
      message = e.message;
    }
    if (!mounted) return ok;
    setState(() => _busy = false);
    if (message != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    return ok;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    String? orNull(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final navigator = Navigator.of(context);
    final ok = await _run(() async {
      await _auth.updateProfile(fullName: _name.text.trim(), email: orNull(_email), country: orNull(_country));
      return 'Profile saved.';
    });
    if (ok && mounted) navigator.maybePop();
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

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    if (user == null) return const SizedBox.shrink(); // signing out

    return Scaffold(
      body: DecoratedPage(
        child: SafeArea(
          child: Form(
            key: _form,
            child: ScrollWithFooter(
              maxWidth: Breakpoints.formMaxWidth,
              content: [
                Row(
                  children: [
                    const AppBackButton(),
                    const SizedBox(width: 12),
                    Text('Edit profile', style: Theme.of(context).textTheme.titleLarge),
                  ],
                ),
                const SizedBox(height: 28),
                Center(
                  child: Stack(
                    children: [
                      ProfileAvatar(user, radius: 48),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Material(
                          color: AppColors.card,
                          shape: const CircleBorder(side: BorderSide(color: AppColors.border)),
                          child: IconButton(
                            tooltip: 'Change photo',
                            iconSize: 18,
                            visualDensity: VisualDensity.compact,
                            onPressed: _busy ? null : _changePhoto,
                            icon: const Icon(Icons.photo_camera_outlined, color: AppColors.primary),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                const FieldLabel('Full name'),
                TextFormField(
                  controller: _name,
                  enabled: !_busy,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(
                    counterText: '',
                    prefixIcon: Icon(Icons.person_outline_rounded, color: AppColors.primary),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Enter your name' : null,
                ),
                const SizedBox(height: 16),
                const FieldLabel('Email (optional)'),
                TextFormField(
                  controller: _email,
                  enabled: !_busy,
                  maxLength: 254,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: 'you@example.com',
                    prefixIcon: Icon(Icons.mail_outline_rounded, color: AppColors.primary),
                  ),
                  validator: (v) {
                    final s = v?.trim() ?? '';
                    return s.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s)
                        ? null
                        : 'Enter a valid email';
                  },
                ),
                const SizedBox(height: 16),
                const FieldLabel('Country (optional)'),
                TextFormField(
                  controller: _country,
                  enabled: !_busy,
                  maxLength: 60,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    counterText: '',
                    hintText: 'India',
                    prefixIcon: Icon(Icons.public_rounded, color: AppColors.primary),
                  ),
                ),
                const SizedBox(height: 16),
                const FieldLabel('Mobile number'),
                TextFormField(
                  initialValue: user.phoneNumber,
                  enabled: false,
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.phone_iphone_rounded),
                    suffixIcon: Icon(Icons.lock_outline_rounded, size: 18),
                    helperText: 'You sign in with this number, so it cannot be changed here.',
                    helperMaxLines: 2,
                  ),
                ),
              ],
              footer: [PrimaryButton(label: 'Save changes', busy: _busy, onPressed: _save, showArrow: false)],
            ),
          ),
        ),
      ),
    );
  }
}
