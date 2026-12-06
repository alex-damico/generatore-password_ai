import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../models/generator_mode.dart';

/// Displays the generated password/passphrase along with a copy-to-clipboard action.
class PasswordOutputBox extends StatelessWidget {
  const PasswordOutputBox({
    required this.value,
    required this.mode,
    required this.onCopy,
    super.key,
  });

  final String value;
  final GeneratorMode mode;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEmpty = value.isEmpty;
    final placeholder = mode == GeneratorMode.passphrase
        ? AppStrings.passphrasePlaceholder
        : AppStrings.passwordPlaceholder;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: SelectableText(
              isEmpty ? placeholder : value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isEmpty ? FontWeight.normal : FontWeight.w600,
                fontFamily: isEmpty ? null : 'monospace',
                color: isEmpty
                    ? AppColors.textPlaceholder
                    : AppColors.textPrimary,
              ),
            ),
          ),
          if (!isEmpty)
            IconButton(
              icon: const Icon(Icons.copy_rounded, size: 20),
              tooltip: AppStrings.copyTooltip,
              onPressed: onCopy,
              color: theme.colorScheme.primary,
            ),
        ],
      ),
    );
  }
}
