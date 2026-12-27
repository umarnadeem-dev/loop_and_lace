import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../utils/image_source.dart';

class CrochetImage extends StatelessWidget {
  final String imagePath;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final BoxFit fit;

  const CrochetImage({
    super.key,
    required this.imagePath,
    this.width,
    this.height,
    this.borderRadius,
    this.fit = BoxFit.cover,
  });

  bool get _isNetworkImage {
    final lower = imagePath.trim().toLowerCase();
    return lower.startsWith('https://') || lower.startsWith('http://');
  }

  Widget _buildFallback(BorderRadius radius) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.peach.withValues(alpha: 0.5),
            AppColors.blush.withValues(alpha: 0.7),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: radius,
      ),
      child: const Center(
        child: Icon(
          Icons.auto_awesome,
          color: AppColors.primary,
          size: 28,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(16);
    final trimmed = imagePath.trim();

    if (trimmed.isEmpty) {
      return ClipRRect(
        borderRadius: radius,
        child: _buildFallback(radius),
      );
    }

    if (ImageSource.isUploaded(trimmed)) {
      final bytes = ImageSource.decode(trimmed);
      return ClipRRect(
        borderRadius: radius,
        child: bytes == null
            ? _buildFallback(radius)
            : Image.memory(
                bytes,
                width: width,
                height: height,
                fit: fit,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => _buildFallback(radius),
              ),
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: _isNetworkImage
          ? Image.network(
              trimmed,
              width: width,
              height: height,
              fit: fit,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Container(
                  width: width,
                  height: height,
                  color: AppColors.surfaceWarm,
                  child: const Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                );
              },
              errorBuilder: (_, _, _) => _buildFallback(radius),
            )
          : Image.asset(
              trimmed,
              width: width,
              height: height,
              fit: fit,
              errorBuilder: (_, _, _) => _buildFallback(radius),
            ),
    );
  }
}
