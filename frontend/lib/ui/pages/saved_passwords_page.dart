import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../state/saved_passwords_controller.dart';
import '../widgets/error_banner.dart';
import '../widgets/saved_password_card.dart';

/// Dedicated screen displaying saved service passwords, search, and expandable details.
class SavedPasswordsPage extends StatefulWidget {
  const SavedPasswordsPage({required this.controller, super.key});

  final SavedPasswordsController controller;

  @override
  State<SavedPasswordsPage> createState() => _SavedPasswordsPageState();
}

class _SavedPasswordsPageState extends State<SavedPasswordsPage> {
  static const Duration _searchDebounceDuration = Duration(milliseconds: 250);

  late final TextEditingController _searchController;
  Timer? _searchDebounce;

  SavedPasswordsController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: _controller.searchQuery);
  }

  @override
  void didUpdateWidget(covariant SavedPasswordsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _searchDebounce?.cancel();
      _searchController.text = _controller.searchQuery;
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(_searchDebounceDuration, () {
      unawaited(_controller.searchSavedPasswords(value));
    });
  }

  void _onSearchSubmitted(String value) {
    _searchDebounce?.cancel();
    unawaited(_controller.searchSavedPasswords(value));
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    unawaited(_controller.clearSearch());
  }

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

  Future<void> _saveEdit(
    BuildContext context, {
    required String serviceName,
    required String username,
    required String password,
    required String notes,
  }) async {
    final updated = await _controller.updateSelectedSavedPassword(
      serviceName: serviceName,
      username: username,
      password: password,
      notes: notes,
    );
    if (!updated || !context.mounted) {
      return;
    }
    _showSnackBar(context, AppStrings.serviceUpdatedSnackbar);
  }

  Future<void> _deleteItem(BuildContext context, int id) async {
    final deleted = await _controller.deleteSavedPassword(id);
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
                listenable: _controller,
                builder: (context, _) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeader(context, theme),
                      const SizedBox(height: 16),
                      _buildSearchField(),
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

  Widget _buildSearchField() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _searchController,
      builder: (context, value, _) {
        return TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          onChanged: _onSearchChanged,
          onSubmitted: _onSearchSubmitted,
          decoration: InputDecoration(
            labelText: AppStrings.searchServicesLabel,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: value.text.isNotEmpty
                ? IconButton(
                    onPressed: _clearSearch,
                    tooltip: AppStrings.clearSearchTooltip,
                    icon: const Icon(Icons.close_rounded),
                  )
                : null,
          ),
        );
      },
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
          onPressed: _controller.isLoadingList
              ? null
              : () => unawaited(_controller.loadSavedPasswords()),
          tooltip: AppStrings.refreshTooltip,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
    );
  }

  Widget _buildContent(BuildContext context, ThemeData theme) {
    if (_controller.isLoadingList && _controller.items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_controller.listErrorMessage != null && _controller.items.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ErrorBanner(message: _controller.listErrorMessage!),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => unawaited(_controller.loadSavedPasswords()),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text(AppStrings.retryButtonLabel),
            ),
          ),
        ],
      );
    }

    if (_controller.items.isEmpty) {
      final colors = AppTheme.colorsOf(context);
      final isFilteredEmpty = _controller.hasActiveSearch;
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
              isFilteredEmpty
                  ? Icons.search_off_rounded
                  : Icons.lock_open_rounded,
              size: 40,
              color: theme.colorScheme.primary.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 12),
            Semantics(
              container: true,
              child: Text(
                isFilteredEmpty
                    ? AppStrings.noSearchResults
                    : AppStrings.noSavedServices,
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
        if (_controller.listErrorMessage != null) ...[
          ErrorBanner(message: _controller.listErrorMessage!),
          const SizedBox(height: 12),
        ],
        if (_controller.isLoadingList) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        for (var i = 0; i < _controller.items.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _buildCard(context, _controller.items[i].id, i),
        ],
      ],
    );
  }

  Widget _buildCard(BuildContext context, int id, int index) {
    final item = _controller.items[index];
    final isSelected = _controller.selectedItemId == id;
    final detail = isSelected ? _controller.selectedDetail : null;

    return SavedPasswordCard(
      key: ValueKey('saved-password-$id'),
      item: item,
      isSelected: isSelected,
      isLoadingDetail: isSelected && _controller.isLoadingDetail,
      detail: detail,
      detailErrorMessage: isSelected ? _controller.detailErrorMessage : null,
      isPasswordVisible: isSelected && _controller.isSelectedPasswordVisible,
      isEditing: isSelected && _controller.isEditingSelected,
      isUpdating: isSelected && _controller.isUpdating,
      editErrorMessage: isSelected ? _controller.editErrorMessage : null,
      isDeleting: _controller.isDeleting(id),
      onTap: () => unawaited(_controller.toggleSelectItem(id)),
      onTogglePasswordVisibility: _controller.toggleSelectedPasswordVisibility,
      onCopyPassword: () {
        final passwordToCopy = detail?.password ?? item.password;
        unawaited(_copyPassword(context, passwordToCopy));
      },
      onStartEdit: _controller.startEditingSelected,
      onEditInputChanged: _controller.clearEditError,
      onSaveEdit: (serviceName, username, password, notes) => unawaited(
        _saveEdit(
          context,
          serviceName: serviceName,
          username: username,
          password: password,
          notes: notes,
        ),
      ),
      onCancelEdit: _controller.cancelEditing,
      onDelete: () => unawaited(_deleteItem(context, id)),
    );
  }
}
