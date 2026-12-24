import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../core/session/session_models.dart';
import '../../ui/app_colors.dart';
import 'profile_api.dart';

/// The user's photo, or their initial on the brand gradient. Photos need the
/// session, so they are fetched through the API client rather than by URL.
class ProfileAvatar extends StatefulWidget {
  const ProfileAvatar(this.user, {super.key, this.radius = 24});
  final UserProfile user;
  final double radius;

  @override
  State<ProfileAvatar> createState() => _ProfileAvatarState();
}

class _ProfileAvatarState extends State<ProfileAvatar> {
  Uint8List? _photo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ProfileAvatar old) {
    super.didUpdateWidget(old);
    if (old.user.photoVersion != widget.user.photoVersion) _load();
  }

  Future<void> _load() async {
    final version = widget.user.photoVersion;
    if (version == null) {
      if (_photo != null) setState(() => _photo = null);
      return;
    }
    try {
      final bytes = await context.read<ProfileApi>().photo();
      if (mounted && version == widget.user.photoVersion) setState(() => _photo = bytes);
    } on ApiException {
      // Keep showing the initial.
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.radius;
    final name = widget.user.fullName?.trim();
    return Container(
      width: r * 2,
      height: r * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: AppColors.buttonGradient,
        image: _photo == null ? null : DecorationImage(image: MemoryImage(_photo!), fit: BoxFit.cover),
      ),
      alignment: Alignment.center,
      child: _photo != null
          ? null
          : name == null || name.isEmpty
              ? Icon(Icons.person_outline_rounded, size: r, color: Colors.white)
              : Text(
                  name.characters.first.toUpperCase(),
                  style: TextStyle(fontSize: r * 0.8, fontWeight: FontWeight.w800, color: Colors.white),
                ),
    );
  }
}
