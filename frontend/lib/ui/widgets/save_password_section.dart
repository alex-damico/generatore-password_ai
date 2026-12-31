import 'package:flutter/material.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import 'error_banner.dart';
import 'success_banner.dart';

/// Form allowing the user to persist the generated password for a service and username.
class SavePasswordSection extends StatelessWidget {
  const SavePasswordSection({
    required this.serviceNameController,
    required this.usernameController,
    required this.notesController,
    required this.isSaving,
    required this.errorMessage,
    required this.successMessage,
    required this.onInputChanged,
    required this.onSave,
    super.key,
  });

  final TextEditingController serviceNameController;
  final TextEditingController usernameController;
  final TextEditingController notesController;
  final bool isSaving;
  final String? errorMessage;
  final String? successMessage;
  final VoidCallback onInputChanged;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);

    final serviceField = TextField(
      controller: serviceNameController,
      textInputAction: TextInputAction.next,
      onChanged: (_) => onInputChanged(),
      decoration: const InputDecoration(
        labelText: AppStrings.serviceNameLabel,
        hintText: AppStrings.serviceNameHint,
        prefixIcon: Icon(Icons.apps_rounded),
      ),
    );

    final usernameField = TextField(
      controller: usernameController,
      textInputAction: TextInputAction.next,
      onChanged: (_) => onInputChanged(),
      decoration: const InputDecoration(
        labelText: AppStrings.usernameLabel,
        hintText: AppStrings.usernameHint,
        prefixIcon: Icon(Icons.person_outline_rounded),
      ),
    );

    final notesField = TextField(
      controller: notesController,
      keyboardType: TextInputType.multiline,
      minLines: 2,
      maxLines: 4,
      textInputAction: TextInputAction.newline,
      onChanged: (_) => onInputChanged(),
      decoration: const InputDecoration(
        labelText: AppStrings.notesOptionalLabel,
        hintText: AppStrings.notesHint,
        prefixIcon: Icon(Icons.notes_rounded),
        alignLabelWithHint: true,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        const SizedBox(height: 16),
        Row(
          children: [
            Icon(
              Icons.bookmark_add_outlined,
              size: 18,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(
              AppStrings.saveSectionTitle,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                color: colors.textHeading,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 360) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  serviceField,
                  const SizedBox(height: 12),
                  usernameField,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: serviceField),
                const SizedBox(width: 12),
                Expanded(child: usernameField),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        notesField,
        if (errorMessage != null) ...[
          const SizedBox(height: 12),
          ErrorBanner(message: errorMessage!),
        ],
        if (successMessage != null) ...[
          const SizedBox(height: 12),
          SuccessBanner(message: successMessage!),
        ],
        const SizedBox(height: 12),
        SizedBox(
          height: 46,
          child: FilledButton.tonalIcon(
            onPressed: isSaving ? null : onSave,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: isSaving
                ? SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: theme.colorScheme.primary,
                    ),
                  )
                : const Icon(Icons.save_outlined, size: 20),
            label: const Text(
              AppStrings.savePasswordButtonLabel,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}
