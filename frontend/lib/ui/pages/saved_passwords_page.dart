import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../state/saved_passwords_controller.dart';
import '../widgets/error_banner.dart';
import '../widgets/saved_password_card.dart';

/// Dedicated screen displaying saved service passwords and their expandable details.
class SavedPasswordsPage extends StatelessWidget {
  const SavedPasswordsPage({required this.controller, super.key});

  final SavedPasswordsController controller;

  Future<void> _copyPassword(BuildContext context, String password) async {
    try {
      await Clipboard.setData(ClipboardData(text: password));
      if (!context.mounted) {
        return;
      }
      _showSnackBar(context, AppStrings.copiedSnackbar);
    } catch (_) {
      if (!context.mounted) {
        return;
      }
      _showSnackBar(context, AppStrings.copyFailedSnackbar);
    }
  }

  Future<void> _deleteItem(BuildContext context, int id) async {
    final deleted = await controller.deleteSavedPassword(id);
    if (!deleted || !context.mounted) {
      return;
    }
    _showSnackBar(context, AppStrings.serviceDeletedSnackbar);
  }

  void _showSnackBar(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Align(
      alignment: Alignment.topCenter,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeader(context, theme),
                      const SizedBox(height: 20),
                      _buildContent(context, theme),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ThemeData theme) {
    final colors = AppTheme.colorsOf(context);
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.bookmarks_rounded,
            color: theme.colorScheme.primary,
            size: 28,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  AppStrings.savedServicesTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: colors.textHeading,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                AppStrings.savedServicesSubtitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: controller.isLoadingList
              ? null
              : () => unawaited(controller.loadSavedPasswords()),
          tooltip: AppStrings.refreshTooltip,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, ThemeData theme) {
    if (controller.isLoadingList && controller.items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (controller.listErrorMessage != null && controller.items.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ErrorBanner(message: controller.listErrorMessage!),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => unawaited(controller.loadSavedPasswords()),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text(AppStrings.retryButtonLabel),
            ),
          ),
        ],
      );
    }

    if (controller.items.isEmpty) {
      final colors = AppTheme.colorsOf(context);
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
        decoration: BoxDecoration(
          color: colors.surfaceSubtle,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.border),
        ),
        child: Column(
          children: [
            Icon(
              Icons.lock_open_rounded,
              size: 40,
              color: theme.colorScheme.primary.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 12),
            Semantics(
              container: true,
              child: Text(
                AppStrings.noSavedServices,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: colors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.listErrorMessage != null) ...[
          ErrorBanner(message: controller.listErrorMessage!),
          const SizedBox(height: 12),
        ],
        if (controller.isLoadingList) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < controller.items.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _buildCard(context, controller.items[i].id, i),
        ],
      ],
    );
  }

  Widget _buildCard(BuildContext context, int id, int index) {
    final item = controller.items[index];
    final isSelected = controller.selectedItemId == id;
    final detail = isSelected ? controller.selectedDetail : null;

    return SavedPasswordCard(
      key: ValueKey('saved-password-$id'),
      item: item,
      isSelected: isSelected,
      isLoadingDetail: isSelected && controller.isLoadingDetail,
      detail: detail,
      detailErrorMessage: isSelected ? controller.detailErrorMessage : null,
      isPasswordVisible: isSelected && controller.isSelectedPasswordVisible,
      isDeleting: controller.isDeleting(id),
      onTap: () => unawaited(controller.toggleSelectItem(id)),
      onTogglePasswordVisibility: controller.toggleSelectedPasswordVisibility,
      onCopyPassword: () {
        final passwordToCopy = detail?.password ?? item.password;
        unawaited(_copyPassword(context, passwordToCopy));
      },
      onDelete: () => unawaited(_deleteItem(context, id)),
    );
  }
}
