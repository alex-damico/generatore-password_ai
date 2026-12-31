import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_formatter.dart';
import '../../models/saved_password.dart';
import 'error_banner.dart';

/// Displays a saved service summary row and an expandable detail/edit panel with actions.
class SavedPasswordCard extends StatelessWidget {
  const SavedPasswordCard({
    required this.item,
    required this.isSelected,
    required this.isLoadingDetail,
    required this.detail,
    required this.detailErrorMessage,
    required this.isPasswordVisible,
    required this.isEditing,
    required this.isUpdating,
    required this.editErrorMessage,
    required this.isDeleting,
    required this.onTap,
    required this.onTogglePasswordVisibility,
    required this.onCopyPassword,
    required this.onStartEdit,
    required this.onEditInputChanged,
    required this.onSaveEdit,
    required this.onCancelEdit,
    required this.onDelete,
    super.key,
  });

  final SavedPassword item;
  final bool isSelected;
  final bool isLoadingDetail;
  final SavedPassword? detail;
  final String? detailErrorMessage;
  final bool isPasswordVisible;
  final bool isEditing;
  final bool isUpdating;
  final String? editErrorMessage;
  final bool isDeleting;
  final VoidCallback onTap;
  final VoidCallback onTogglePasswordVisibility;
  final VoidCallback onCopyPassword;
  final VoidCallback onStartEdit;
  final VoidCallback onEditInputChanged;
  final void Function(
    String serviceName,
    String username,
    String password,
    String notes,
  )
  onSaveEdit;
  final VoidCallback onCancelEdit;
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
            onTap: isUpdating ? null : onTap,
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
                    style: TextStyle(fontSize: 12, color: colors.textSecondary),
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

    if (isEditing) {
      return _SavedPasswordEditForm(
        key: ValueKey('edit-form-${resolved.id}'),
        initialItem: resolved,
        isUpdating: isUpdating,
        errorMessage: editErrorMessage,
        onInputChanged: onEditInputChanged,
        onSave: onSaveEdit,
        onCancel: onCancelEdit,
      );
    }

    final resolvedNotes = normalizeNotes(resolved.notes);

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
          label: AppStrings.notesLabel,
          value: resolvedNotes ?? AppStrings.noNotesPlaceholder,
          muted: resolvedNotes == null,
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
              onPressed: isDeleting ? null : onStartEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text(AppStrings.editAction),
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

class _SavedPasswordEditForm extends StatefulWidget {
  const _SavedPasswordEditForm({
    required this.initialItem,
    required this.isUpdating,
    required this.errorMessage,
    required this.onInputChanged,
    required this.onSave,
    required this.onCancel,
    super.key,
  });

  final SavedPassword initialItem;
  final bool isUpdating;
  final String? errorMessage;
  final VoidCallback onInputChanged;
  final void Function(
    String serviceName,
    String username,
    String password,
    String notes,
  )
  onSave;
  final VoidCallback onCancel;

  @override
  State<_SavedPasswordEditForm> createState() => _SavedPasswordEditFormState();
}

class _SavedPasswordEditFormState extends State<_SavedPasswordEditForm> {
  late final TextEditingController _serviceNameController;
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    _serviceNameController = TextEditingController(
      text: widget.initialItem.serviceName,
    );
    _usernameController = TextEditingController(
      text: widget.initialItem.username,
    );
    _passwordController = TextEditingController(
      text: widget.initialItem.password,
    );
    _notesController = TextEditingController(
      text: widget.initialItem.notes ?? '',
    );
  }

  @override
  void dispose() {
    _serviceNameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.isUpdating) {
      return;
    }
    widget.onSave(
      _serviceNameController.text,
      _usernameController.text,
      _passwordController.text,
      _notesController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _serviceNameController,
          enabled: !widget.isUpdating,
          textInputAction: TextInputAction.next,
          onChanged: (_) => widget.onInputChanged(),
          decoration: const InputDecoration(
            labelText: AppStrings.serviceNameLabel,
            prefixIcon: Icon(Icons.apps_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _usernameController,
          enabled: !widget.isUpdating,
          textInputAction: TextInputAction.next,
          onChanged: (_) => widget.onInputChanged(),
          decoration: const InputDecoration(
            labelText: AppStrings.usernameLabel,
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          enabled: !widget.isUpdating,
          textInputAction: TextInputAction.next,
          style: const TextStyle(fontFamily: 'monospace'),
          onChanged: (_) => widget.onInputChanged(),
          decoration: const InputDecoration(
            labelText: AppStrings.passwordFieldLabel,
            prefixIcon: Icon(Icons.key_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notesController,
          enabled: !widget.isUpdating,
          keyboardType: TextInputType.multiline,
          minLines: 2,
          maxLines: 4,
          textInputAction: TextInputAction.newline,
          onChanged: (_) => widget.onInputChanged(),
          decoration: const InputDecoration(
            labelText: AppStrings.notesOptionalLabel,
            prefixIcon: Icon(Icons.notes_rounded),
            alignLabelWithHint: true,
          ),
        ),
        if (widget.errorMessage != null) ...[
          const SizedBox(height: 12),
          ErrorBanner(message: widget.errorMessage!),
        ],
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: widget.isUpdating ? null : _submit,
              icon: widget.isUpdating
                  ? SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.colorScheme.primary,
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 18),
              label: const Text(AppStrings.saveChangesAction),
            ),
            OutlinedButton.icon(
              onPressed: widget.isUpdating ? null : widget.onCancel,
              icon: const Icon(Icons.close_rounded, size: 18),
              label: const Text(AppStrings.cancelAction),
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
    this.muted = false,
  });

  final String label;
  final String value;
  final bool monospace;
  final bool muted;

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
                fontWeight: muted ? FontWeight.w400 : FontWeight.w500,
                fontStyle: muted ? FontStyle.italic : FontStyle.normal,
                fontFamily: monospace ? 'monospace' : null,
                color: muted ? colors.textSecondary : colors.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
