import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

class ProductMediaThumbnail extends StatelessWidget {
  const ProductMediaThumbnail({
    super.key,
    this.mediaUrl,
    this.mediaType = 'image',
    this.width,
    this.height,
    this.borderRadius = 12,
    this.iconSize = 36,
  });

  final String? mediaUrl;
  final String mediaType;
  final double? width;
  final double? height;
  final double borderRadius;
  final double iconSize;

  Uint8List? _decodeDataUri(String uri) {
    final commaIdx = uri.indexOf(',');
    if (commaIdx < 0) return null;
    try {
      return base64Decode(uri.substring(commaIdx + 1));
    } catch (_) {
      return null;
    }
  }

  bool get _isVideo =>
      mediaType.toLowerCase() == 'video' ||
      (mediaUrl != null &&
          (mediaUrl!.startsWith('data:video/') ||
              mediaUrl!.toLowerCase().endsWith('.mp4') ||
              mediaUrl!.toLowerCase().endsWith('.mov') ||
              mediaUrl!.toLowerCase().endsWith('.webm')));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final url = mediaUrl?.trim() ?? '';

    Widget content;
    if (url.isEmpty) {
      content = Container(
        color: theme.colorScheme.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(
          Icons.inventory_2,
          size: iconSize,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
      );
    } else if (_isVideo) {
      content = Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.deepPurple.shade800,
              Colors.indigo.shade900,
            ],
          ),
        ),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.play_arrow_rounded,
                size: iconSize * 0.85,
                color: Colors.white,
              ),
            ),
            if ((height ?? 100) >= 60) ...[
              const SizedBox(height: 4),
              const Text(
                'VIDEO',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ],
        ),
      );
    } else if (url.startsWith('data:image/')) {
      final bytes = _decodeDataUri(url);
      if (bytes != null) {
        content = Image.memory(
          bytes,
          fit: BoxFit.cover,
          width: width,
          height: height,
          errorBuilder: (_, _, _) => _buildFallback(theme),
        );
      } else {
        content = _buildFallback(theme);
      }
    } else {
      content = Image.network(
        url,
        fit: BoxFit.cover,
        width: width,
        height: height,
        errorBuilder: (_, _, _) => _buildFallback(theme),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: width,
        height: height,
        child: content,
      ),
    );
  }

  Widget _buildFallback(ThemeData theme) {
    return Container(
      color: theme.colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.broken_image_outlined,
        size: iconSize,
        color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
      ),
    );
  }
}
