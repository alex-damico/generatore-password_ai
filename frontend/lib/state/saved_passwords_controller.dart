import 'package:flutter/foundation.dart';

import '../core/constants/app_strings.dart';
import '../models/saved_password.dart';
import '../services/saved_password_service.dart';

/// Holds UI state and orchestrates CRUD operations for saved service passwords.
class SavedPasswordsController extends ChangeNotifier {
  SavedPasswordsController({
    required SavedPasswordService service,
    bool ownsService = false,
  }) : _service = service,
       _ownsService = ownsService;

  final SavedPasswordService _service;
  final bool _ownsService;

  List<SavedPassword> _items = const [];
  bool _isLoadingList = false;
  String? _listErrorMessage;
  String _searchQuery = '';
  int _listRequestVersion = 0;

  int? _selectedItemId;
  SavedPassword? _selectedDetail;
  bool _isLoadingDetail = false;
  String? _detailErrorMessage;
  bool _isSelectedPasswordVisible = false;

  bool _isEditingSelected = false;
  bool _isUpdating = false;
  String? _editErrorMessage;

  bool _isSaving = false;
  String? _saveErrorMessage;
  String? _saveSuccessMessage;

  final Set<int> _deletingIds = {};
  bool _isDisposed = false;

  List<SavedPassword> get items => List.unmodifiable(_items);
  bool get isLoadingList => _isLoadingList;
  String? get listErrorMessage => _listErrorMessage;
  String get searchQuery => _searchQuery;
  bool get hasActiveSearch => _searchQuery.trim().isNotEmpty;

  int? get selectedItemId => _selectedItemId;
  SavedPassword? get selectedDetail => _selectedDetail;
  bool get isLoadingDetail => _isLoadingDetail;
  String? get detailErrorMessage => _detailErrorMessage;
  bool get isSelectedPasswordVisible => _isSelectedPasswordVisible;

  bool get isEditingSelected => _isEditingSelected;
  bool get isUpdating => _isUpdating;
  String? get editErrorMessage => _editErrorMessage;

  bool get isSaving => _isSaving;
  String? get saveErrorMessage => _saveErrorMessage;
  String? get saveSuccessMessage => _saveSuccessMessage;

  bool isDeleting(int id) => _deletingIds.contains(id);

  /// Clears inline save feedback messages (e.g. when inputs or generated password change).
  void clearSaveFeedback() {
    if (_saveErrorMessage == null && _saveSuccessMessage == null) {
      return;
    }
    _saveErrorMessage = null;
    _saveSuccessMessage = null;
    _safeNotifyListeners();
  }

  /// Validates and persists a generated password for the given service and username.
  /// Returns `true` when the password was successfully saved.
  Future<bool> savePassword({
    required String serviceName,
    required String username,
    required String password,
    String? notes,
  }) async {
    if (_isSaving) {
      return false;
    }

    final trimmedServiceName = serviceName.trim();
    final trimmedUsername = username.trim();
    final trimmedPassword = password.trim();
    final normalizedNotes = normalizeNotes(notes);

    if (trimmedServiceName.isEmpty || trimmedUsername.isEmpty) {
      _saveErrorMessage = AppStrings.saveValidationError;
      _saveSuccessMessage = null;
      _safeNotifyListeners();
      return false;
    }

    if (trimmedPassword.isEmpty) {
      _saveErrorMessage = AppStrings.generateBeforeSaveError;
      _saveSuccessMessage = null;
      _safeNotifyListeners();
      return false;
    }

    _isSaving = true;
    _saveErrorMessage = null;
    _saveSuccessMessage = null;
    _safeNotifyListeners();

    try {
      final saved = await _service.save(
        SavePasswordRequest(
          serviceName: trimmedServiceName,
          username: trimmedUsername,
          password: password,
          notes: normalizedNotes,
        ),
      );
      if (!hasActiveSearch || _matchesActiveSearch(saved)) {
        _items = [saved, ..._items.where((item) => item.id != saved.id)];
      }
      _saveSuccessMessage = AppStrings.passwordSavedMessage;
      return true;
    } on SavedPasswordException catch (error) {
      _saveErrorMessage = error.message;
      return false;
    } catch (_) {
      _saveErrorMessage = AppStrings.networkError;
      return false;
    } finally {
      _isSaving = false;
      _safeNotifyListeners();
    }
  }

  /// Fetches saved services from `GET /saved-passwords`, preserving any active search filter.
  Future<void> loadSavedPasswords() => _fetchList();

  /// Updates the active search query and reloads matching services from the backend.
  Future<void> searchSavedPasswords(String query) {
    _searchQuery = query;
    return _fetchList();
  }

  /// Clears the active search query and reloads the full list of saved services.
  Future<void> clearSearch() {
    _searchQuery = '';
    return _fetchList();
  }

  Future<void> _fetchList() async {
    final requestVersion = ++_listRequestVersion;
    final trimmedQuery = _searchQuery.trim();

    _isLoadingList = true;
    _listErrorMessage = null;
    _resetEditingState();
    _safeNotifyListeners();

    try {
      final fetched = await _service.fetchAll(
        search: trimmedQuery.isEmpty ? null : trimmedQuery,
      );
      if (requestVersion != _listRequestVersion) {
        return;
      }

      _items = fetched;

      // Clear selection if the previously selected item no longer exists,
      // or refresh the cached detail when it is still present.
      if (_selectedItemId != null) {
        final matchingIndex = _items.indexWhere(
          (item) => item.id == _selectedItemId,
        );
        if (matchingIndex == -1) {
          _resetSelection();
        } else if (_selectedDetail != null) {
          _selectedDetail = _items[matchingIndex];
        }
      }
    } on SavedPasswordException catch (error) {
      if (requestVersion != _listRequestVersion) {
        return;
      }
      _listErrorMessage = error.message;
    } catch (_) {
      if (requestVersion != _listRequestVersion) {
        return;
      }
      _listErrorMessage = AppStrings.networkError;
    } finally {
      if (requestVersion == _listRequestVersion) {
        _isLoadingList = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Selects a saved service and loads its full detail via `GET /saved-passwords/{id}`.
  /// Tapping the already selected service collapses its detail view.
  Future<void> toggleSelectItem(int id) async {
    if (_selectedItemId == id) {
      _resetSelection();
      _safeNotifyListeners();
      return;
    }

    _selectedItemId = id;
    _selectedDetail = null;
    _detailErrorMessage = null;
    _isSelectedPasswordVisible = false;
    _resetEditingState();
    _isLoadingDetail = true;
    _safeNotifyListeners();

    try {
      final detail = await _service.fetchById(id);
      if (_selectedItemId != id) {
        return;
      }
      _selectedDetail = detail;
      _items = _items
          .map((item) => item.id == detail.id ? detail : item)
          .toList();
    } on SavedPasswordException catch (error) {
      if (_selectedItemId != id) {
        return;
      }
      _detailErrorMessage = error.message;
    } catch (_) {
      if (_selectedItemId != id) {
        return;
      }
      _detailErrorMessage = AppStrings.networkError;
    } finally {
      if (_selectedItemId == id) {
        _isLoadingDetail = false;
        _safeNotifyListeners();
      }
    }
  }

  /// Toggles visibility of the currently selected service's password.
  void toggleSelectedPasswordVisibility() {
    if (_selectedDetail == null) {
      return;
    }
    _isSelectedPasswordVisible = !_isSelectedPasswordVisible;
    _safeNotifyListeners();
  }

  /// Enters edit mode for the currently selected saved service.
  void startEditingSelected() {
    final detail = _selectedDetail;
    if (detail == null || _isLoadingDetail || isDeleting(detail.id)) {
      return;
    }
    _isEditingSelected = true;
    _editErrorMessage = null;
    _safeNotifyListeners();
  }

  /// Exits edit mode without saving changes.
  void cancelEditing() {
    if (_isUpdating) {
      return;
    }
    if (!_isEditingSelected && _editErrorMessage == null) {
      return;
    }
    _resetEditingState();
    _safeNotifyListeners();
  }

  /// Clears inline edit validation or API error feedback when inputs change.
  void clearEditError() {
    if (_editErrorMessage == null) {
      return;
    }
    _editErrorMessage = null;
    _safeNotifyListeners();
  }

  /// Validates and persists changes to the currently selected saved service via
  /// `PUT /saved-passwords/{id}`. Returns `true` when updated successfully.
  Future<bool> updateSelectedSavedPassword({
    required String serviceName,
    required String username,
    required String password,
    String? notes,
  }) async {
    final detail = _selectedDetail;
    if (_isUpdating || !_isEditingSelected || detail == null) {
      return false;
    }

    final trimmedServiceName = serviceName.trim();
    final trimmedUsername = username.trim();
    final trimmedPassword = password.trim();
    final normalizedNotes = normalizeNotes(notes);

    if (trimmedServiceName.isEmpty ||
        trimmedUsername.isEmpty ||
        trimmedPassword.isEmpty) {
      _editErrorMessage = AppStrings.editValidationError;
      _safeNotifyListeners();
      return false;
    }

    final targetId = detail.id;
    _isUpdating = true;
    _editErrorMessage = null;
    _safeNotifyListeners();

    try {
      final updated = await _service.updateSavedPassword(
        id: targetId,
        serviceName: trimmedServiceName,
        username: trimmedUsername,
        password: password,
        notes: normalizedNotes,
      );
      _items = _items
          .map((item) => item.id == updated.id ? updated : item)
          .toList();
      if (_selectedItemId == updated.id) {
        _selectedDetail = updated;
        _resetEditingState();
      }
      return true;
    } on SavedPasswordException catch (error) {
      if (_selectedItemId == targetId) {
        _editErrorMessage = error.message;
      }
      return false;
    } catch (_) {
      if (_selectedItemId == targetId) {
        _editErrorMessage = AppStrings.networkError;
      }
      return false;
    } finally {
      _isUpdating = false;
      _safeNotifyListeners();
    }
  }

  /// Deletes a saved service via `DELETE /saved-passwords/{id}`.
  /// Returns `true` when deleted successfully.
  Future<bool> deleteSavedPassword(int id) async {
    if (_deletingIds.contains(id)) {
      return false;
    }

    _deletingIds.add(id);
    _detailErrorMessage = null;
    _listErrorMessage = null;
    if (_selectedItemId == id) {
      _resetEditingState();
    }
    _safeNotifyListeners();

    try {
      await _service.delete(id);
      _items = _items.where((item) => item.id != id).toList();
      if (_selectedItemId == id) {
        _resetSelection();
      }
      return true;
    } on SavedPasswordException catch (error) {
      if (_selectedItemId == id) {
        _detailErrorMessage = error.message;
      } else {
        _listErrorMessage = error.message;
      }
      return false;
    } catch (_) {
      if (_selectedItemId == id) {
        _detailErrorMessage = AppStrings.networkError;
      } else {
        _listErrorMessage = AppStrings.networkError;
      }
      return false;
    } finally {
      _deletingIds.remove(id);
      _safeNotifyListeners();
    }
  }

  bool _matchesActiveSearch(SavedPassword item) {
    final normalizedQuery = _searchQuery.trim().toLowerCase();
    if (normalizedQuery.isEmpty) {
      return true;
    }
    return item.serviceName.toLowerCase().contains(normalizedQuery) ||
        item.username.toLowerCase().contains(normalizedQuery) ||
        (item.notes?.toLowerCase().contains(normalizedQuery) ?? false);
  }

  void _resetSelection() {
    _selectedItemId = null;
    _selectedDetail = null;
    _isLoadingDetail = false;
    _detailErrorMessage = null;
    _isSelectedPasswordVisible = false;
    _resetEditingState();
  }

  void _resetEditingState() {
    _isEditingSelected = false;
    _editErrorMessage = null;
  }

  void _safeNotifyListeners() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    if (_ownsService) {
      _service.dispose();
    }
    super.dispose();
  }
}
