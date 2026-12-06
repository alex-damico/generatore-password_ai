import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Displays validation or network error feedback inline.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colorsOf(context);

    return Semantics(
      container: true,
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors.errorBackground,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: colors.errorBorder),
        ),
        child: Row(
          children: [
            Icon(Icons.error_outline, color: colors.errorIcon, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: colors.errorText, fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
