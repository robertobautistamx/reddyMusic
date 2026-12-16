import 'dart:io';

import 'package:flutter/material.dart';

import '../models/user_profile.dart';

class UserAvatar extends StatelessWidget {
  const UserAvatar({
    super.key,
    required this.profile,
    this.size = 40,
    this.borderColor,
    this.borderWidth = 0,
  });

  final UserProfile profile;
  final double size;
  final Color? borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final innerSize = (size - borderWidth * 2).clamp(16.0, size);
    final cachePx = (innerSize * 3).round().clamp(64, 384);

    Widget fallback() {
      return Container(
        width: innerSize,
        height: innerSize,
        color: cs.primaryContainer,
        alignment: Alignment.center,
        child: Text(
          profile.initials,
          maxLines: 1,
          style: TextStyle(
            color: cs.onPrimaryContainer,
            fontWeight: FontWeight.w800,
            fontSize: (innerSize * 0.38).clamp(11.0, 32.0),
          ),
        ),
      );
    }

    final avatarPath = profile.avatarPath;
    final content = (avatarPath != null && avatarPath.isNotEmpty)
        ? Image.file(
            File(avatarPath),
            width: innerSize,
            height: innerSize,
            fit: BoxFit.cover,
            cacheWidth: cachePx,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => fallback(),
          )
        : fallback();

    if (borderWidth <= 0) {
      return SizedBox(
        width: size,
        height: size,
        child: ClipOval(child: content),
      );
    }

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(borderWidth),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: borderColor ?? cs.surface,
      ),
      child: ClipOval(child: content),
    );
  }
}
