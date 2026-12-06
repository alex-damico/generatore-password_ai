import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/saved_password.dart';
import 'error_banner.dart';

/// Displays a saved service summary row and an expandable detail panel with actions.
class SavedPasswordCard extends StatelessWidget {
  const SavedPasswordCard({
    required this.item,
    required this.isSelected,
    required this.isLoadingDetail,
    required this.detail,
    required this.detailErrorMessage,
    required this.isPasswordVisible,
    required this.isDeleting,
    required this.onTap,
    required this.onTogglePasswordVisibility,
    required this.onCopyPassword,
    required this.onDelete,
    super.key,
  });

  final SavedPassword item;
  final bool isSelected;
  final bool isLoadingDetail;
  final SavedPassword? detail;
  final String? detailErrorMessage;
  final bool isPasswordVisible;
  final bool isDeleting;
  final VoidCallback onTap;
  final VoidCallback onTogglePasswordVisibility;
  final VoidCallback onCopyPassword;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);
    final initial = item.serviceName.trim().isNotEmpty
        ? item.serviceName.trim()[0].toUpperCase()
        : '?';

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.55)
              : colors.border,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(
                          alpha: 0.12,
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        initial,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.serviceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: colors.textHeading,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.username,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatCreatedAt(item.createdAt),
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    isSelected
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: colors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (isSelected) ...[
            const Divider(height: 1),
            Container(
              color: colors.surfaceSubtle,
              padding: const EdgeInsets.all(16),
              child: _buildDetailBody(context, colors),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailBody(BuildContext context, AppColorTokens colors) {
    if (isLoadingDetail) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }

    if (detailErrorMessage != null) {
      return ErrorBanner(message: detailErrorMessage!);
    }

    final resolved = detail;
    if (resolved == null) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DetailFieldRow(
          label: AppStrings.serviceNameLabel,
          value: resolved.serviceName,
        ),
        const SizedBox(height: 10),
        _DetailFieldRow(
          label: AppStrings.usernameLabel,
          value: resolved.username,
        ),
        const SizedBox(height: 10),
        _DetailFieldRow(
          label: AppStrings.passwordFieldLabel,
          value: isPasswordVisible
              ? resolved.password
              : AppStrings.maskedPasswordPlaceholder,
          monospace: isPasswordVisible,
        ),
        const SizedBox(height: 10),
        _DetailFieldRow(
          label: AppStrings.createdAtLabel,
          value: formatCreatedAt(resolved.createdAt),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: onTogglePasswordVisibility,
              icon: Icon(
                isPasswordVisible
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 18,
              ),
              label: Text(
                isPasswordVisible
                    ? AppStrings.hidePasswordAction
                    : AppStrings.showPasswordAction,
              ),
            ),
            OutlinedButton.icon(
              onPressed: onCopyPassword,
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text(AppStrings.copyAction),
            ),
            OutlinedButton.icon(
              onPressed: isDeleting ? null : onDelete,
              style: OutlinedButton.styleFrom(
                foregroundColor: colors.errorText,
                side: BorderSide(color: colors.errorBorder),
              ),
              icon: isDeleting
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: colors.errorIcon,
                      ),
                    )
                  : const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text(AppStrings.deleteAction),
            ),
          ],
        ),
      ],
    );
  }
}

class _DetailFieldRow extends StatelessWidget {
  const _DetailFieldRow({
    required this.label,
    required this.value,
    this.monospace = false,
  });

  final String label;
  final String value;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final colors = AppTheme.colorsOf(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Semantics(
            container: true,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ),
        ),
        Expanded(
          child: Semantics(
            container: true,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                fontFamily: monospace ? 'monospace' : null,
                color: colors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
