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

  int? _selectedItemId;
  SavedPassword? _selectedDetail;
  bool _isLoadingDetail = false;
  String? _detailErrorMessage;
  bool _isSelectedPasswordVisible = false;

  bool _isSaving = false;
  String? _saveErrorMessage;
  String? _saveSuccessMessage;

  final Set<int> _deletingIds = {};
  bool _isDisposed = false;

  List<SavedPassword> get items => List.unmodifiable(_items);
  bool get isLoadingList => _isLoadingList;
  String? get listErrorMessage => _listErrorMessage;

  int? get selectedItemId => _selectedItemId;
  SavedPassword? get selectedDetail => _selectedDetail;
  bool get isLoadingDetail => _isLoadingDetail;
  String? get detailErrorMessage => _detailErrorMessage;
  bool get isSelectedPasswordVisible => _isSelectedPasswordVisible;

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
  }) async {
    if (_isSaving) {
      return false;
    }

    final trimmedServiceName = serviceName.trim();
    final trimmedUsername = username.trim();
    final trimmedPassword = password.trim();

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
        ),
      );
      _items = [saved, ..._items.where((item) => item.id != saved.id)];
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

  /// Fetches the full list of saved services from `GET /saved-passwords`.
  Future<void> loadSavedPasswords() async {
    if (_isLoadingList) {
      return;
    }

    _isLoadingList = true;
    _listErrorMessage = null;
    _safeNotifyListeners();

    try {
      final fetched = await _service.fetchAll();
      _items = fetched;

      // Clear selection if the previously selected item no longer exists.
      if (_selectedItemId != null &&
          !_items.any((item) => item.id == _selectedItemId)) {
        _resetSelection();
      }
    } on SavedPasswordException catch (error) {
      _listErrorMessage = error.message;
    } catch (_) {
      _listErrorMessage = AppStrings.networkError;
    } finally {
      _isLoadingList = false;
      _safeNotifyListeners();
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

  /// Deletes a saved service via `DELETE /saved-passwords/{id}`.
  /// Returns `true` when deleted successfully.
  Future<bool> deleteSavedPassword(int id) async {
    if (_deletingIds.contains(id)) {
      return false;
    }

    _deletingIds.add(id);
    _detailErrorMessage = null;
    _listErrorMessage = null;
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

  void _resetSelection() {
    _selectedItemId = null;
    _selectedDetail = null;
    _isLoadingDetail = false;
    _detailErrorMessage = null;
    _isSelectedPasswordVisible = false;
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
