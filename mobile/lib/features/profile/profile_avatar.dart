import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/http_transport.dart';
import '../../core/session/session_models.dart';
import 'profile_api.dart';

/// The user's photo, or their initial. Photos need the session, so they are
/// fetched through the API client rather than by URL.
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
    if (version == null) return;
    try {
      final bytes = await context.read<ProfileApi>().photo();
      if (mounted && version == widget.user.photoVersion) setState(() => _photo = bytes);
    } on ApiException {
      // Keep showing the initial.
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.user.fullName;
    return CircleAvatar(
      radius: widget.radius,
      foregroundImage: _photo == null ? null : MemoryImage(_photo!),
      child: name == null || name.isEmpty
          ? Icon(Icons.person_outline, size: widget.radius)
          : Text(name.characters.first.toUpperCase(), style: TextStyle(fontSize: widget.radius * 0.8)),
    );
  }
}
