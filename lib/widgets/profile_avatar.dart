import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/image_source.dart';

/// Round profile or studio photo that falls back to the first letter of
/// [name] when there is no photo or it cannot be loaded.
class ProfileAvatar extends StatelessWidget {
  final String name;
  final String? imagePath;
  final double size;

  const ProfileAvatar({
    super.key,
    required this.name,
    this.imagePath,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final letter = Center(
      child: Text(
        trimmed.isEmpty ? 'A' : trimmed.characters.first.toUpperCase(),
        style: AppTypography.serif(
          fontSize: size * 0.42,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
    );

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: AppColors.blush,
        shape: BoxShape.circle,
      ),
      child: _photo(letter) ?? letter,
    );
  }

  Widget? _photo(Widget fallback) {
    final path = imagePath?.trim() ?? '';
    if (path.isEmpty) return null;
    if (ImageSource.isUploaded(path)) {
      final bytes = ImageSource.decode(path);
      if (bytes == null) return null;
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    if (path.startsWith('http')) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    }
    return Image.asset(
      path,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
