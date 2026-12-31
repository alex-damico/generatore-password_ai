import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/constants/app_strings.dart';
import 'package:frontend/models/saved_password.dart';
import 'package:frontend/services/saved_password_service.dart';
import 'package:frontend/state/saved_passwords_controller.dart';

class _FakeSavedPasswordService implements SavedPasswordService {
  List<SavedPassword> stored = [];
  SavedPasswordException? nextError;
  Future<List<SavedPassword>> Function(String? search)? onFetchAll;
  final List<String?> fetchAllCalls = [];
  final List<SavePasswordRequest> saveCalls = [];
  final List<
    ({
      int id,
      String serviceName,
      String username,
      String password,
      String? notes,
    })
  >
  updateCalls = [];
  final List<int> fetchByIdCalls = [];
  final List<int> deleteCalls = [];
  bool disposed = false;

  @override
  Future<List<SavedPassword>> fetchAll({String? search}) async {
    fetchAllCalls.add(search);
    if (onFetchAll != null) {
      return onFetchAll!(search);
    }
    if (nextError != null) {
      throw nextError!;
    }
    if (search == null || search.trim().isEmpty) {
      return List<SavedPassword>.from(stored);
    }
    final normalized = search.trim().toLowerCase();
    return stored
        .where(
          (item) =>
              item.serviceName.toLowerCase().contains(normalized) ||
              item.username.toLowerCase().contains(normalized) ||
              (item.notes?.toLowerCase().contains(normalized) ?? false),
        )
        .toList();
  }

  @override
  Future<SavedPassword> fetchById(int id) async {
    fetchByIdCalls.add(id);
    if (nextError != null) {
      throw nextError!;
    }
    return stored.firstWhere(
      (item) => item.id == id,
      orElse: () => const SavedPassword(
        id: 0,
        serviceName: 'Missing',
        username: 'missing',
        password: 'missing',
        createdAt: '2026-12-06T11:00:00Z',
      ),
    );
  }

  @override
  Future<SavedPassword> save(SavePasswordRequest request) async {
    saveCalls.add(request);
    if (nextError != null) {
      throw nextError!;
    }
    final created = SavedPassword(
      id: stored.length + 1,
      serviceName: request.serviceName,
      username: request.username,
      password: request.password,
      notes: normalizeNotes(request.notes),
      createdAt: '2026-12-06T11:00:00Z',
    );
    stored = [created, ...stored];
    return created;
  }

  @override
  Future<SavedPassword> updateSavedPassword({
    required int id,
    required String serviceName,
    required String username,
    required String password,
    String? notes,
  }) async {
    updateCalls.add((
      id: id,
      serviceName: serviceName,
      username: username,
      password: password,
      notes: notes,
    ));
    if (nextError != null) {
      throw nextError!;
    }
    final existing = stored.firstWhere(
      (item) => item.id == id,
      orElse: () => const SavedPassword(
        id: 0,
        serviceName: 'Missing',
        username: 'missing',
        password: 'missing',
        createdAt: '2026-12-06T11:00:00Z',
      ),
    );
    final updated = SavedPassword(
      id: id,
      serviceName: serviceName,
      username: username,
      password: password,
      notes: normalizeNotes(notes),
      createdAt: existing.createdAt,
    );
    stored = stored.map((item) => item.id == id ? updated : item).toList();
    return updated;
  }

  @override
  Future<void> delete(int id) async {
    deleteCalls.add(id);
    if (nextError != null) {
      throw nextError!;
    }
    stored = stored.where((item) => item.id != id).toList();
  }

  @override
  void dispose() {
    disposed = true;
  }
}

void main() {
  group('SavedPasswordsController', () {
    test('validates required serviceName and username before saving', () async {
      final service = _FakeSavedPasswordService();
      final controller = SavedPasswordsController(service: service);

      final result = await controller.savePassword(
        serviceName: '   ',
        username: '',
        password: 'Generated1!',
      );

      expect(result, isFalse);
      expect(controller.saveErrorMessage, AppStrings.saveValidationError);
      expect(controller.saveSuccessMessage, isNull);
      expect(service.saveCalls, isEmpty);

      controller.dispose();
    });

    test('validates non-empty generated password before saving', () async {
      final service = _FakeSavedPasswordService();
      final controller = SavedPasswordsController(service: service);

      final result = await controller.savePassword(
        serviceName: 'GitHub',
        username: 'mario.rossi',
        password: '',
      );

      expect(result, isFalse);
      expect(controller.saveErrorMessage, AppStrings.generateBeforeSaveError);
      expect(service.saveCalls, isEmpty);

      controller.dispose();
    });

    test(
      'saves trimmed serviceName and username and sets success feedback',
      () async {
        final service = _FakeSavedPasswordService();
        final controller = SavedPasswordsController(service: service);

        final result = await controller.savePassword(
          serviceName: '  GitHub  ',
          username: '  mario.rossi  ',
          password: 'Ab1!Cd2@Ef3#Gh4\$',
        );

        expect(result, isTrue);
        expect(controller.saveSuccessMessage, AppStrings.passwordSavedMessage);
        expect(controller.saveErrorMessage, isNull);
        expect(service.saveCalls, [
          const SavePasswordRequest(
            serviceName: 'GitHub',
            username: 'mario.rossi',
            password: 'Ab1!Cd2@Ef3#Gh4\$',
          ),
        ]);
        expect(controller.items, hasLength(1));

        controller.dispose();
      },
    );

    test(
      'saves optional trimmed notes and normalizes whitespace-only notes to null',
      () async {
        final service = _FakeSavedPasswordService();
        final controller = SavedPasswordsController(service: service);

        final savedWithNotes = await controller.savePassword(
          serviceName: 'GitHub',
          username: 'mario.rossi',
          password: 'Ab1!Cd2@Ef3#Gh4\$',
          notes: '  Account lavoro  ',
        );
        expect(savedWithNotes, isTrue);
        expect(service.saveCalls.last.notes, 'Account lavoro');
        expect(controller.items.first.notes, 'Account lavoro');

        final savedWithBlankNotes = await controller.savePassword(
          serviceName: 'Gmail',
          username: 'mario@example.com',
          password: 'Xy9!Za8@Bc7#De6\$',
          notes: '   \n  ',
        );
        expect(savedWithBlankNotes, isTrue);
        expect(service.saveCalls.last.notes, isNull);
        expect(controller.items.first.notes, isNull);

        controller.dispose();
      },
    );

    test(
      'loads list, fetches detail on selection, and masks password by default',
      () async {
        final service = _FakeSavedPasswordService()
          ..stored = const [
            SavedPassword(
              id: 2,
              serviceName: 'GitHub',
              username: 'mario.rossi',
              password: 'SecretGitHubPassword!',
              createdAt: '2026-12-06T11:30:00Z',
            ),
            SavedPassword(
              id: 1,
              serviceName: 'Gmail',
              username: 'mario@example.com',
              password: 'SecretGmailPassword!',
              createdAt: '2026-12-06T11:00:00Z',
            ),
          ];
        final controller = SavedPasswordsController(service: service);

        await controller.loadSavedPasswords();
        expect(controller.items, hasLength(2));

        await controller.toggleSelectItem(2);
        expect(service.fetchByIdCalls, [2]);
        expect(controller.selectedItemId, 2);
        expect(controller.selectedDetail?.serviceName, 'GitHub');
        expect(controller.isSelectedPasswordVisible, isFalse);

        controller.toggleSelectedPasswordVisibility();
        expect(controller.isSelectedPasswordVisible, isTrue);

        // Selecting another item resets visibility back to masked.
        await controller.toggleSelectItem(1);
        expect(service.fetchByIdCalls, [2, 1]);
        expect(controller.selectedItemId, 1);
        expect(controller.selectedDetail?.serviceName, 'Gmail');
        expect(controller.isSelectedPasswordVisible, isFalse);

        // Clicking selected item again collapses it.
        await controller.toggleSelectItem(1);
        expect(controller.selectedItemId, isNull);
        expect(controller.selectedDetail, isNull);

        controller.dispose();
      },
    );

    test(
      'deletes item, clears selection, and disposes owned service',
      () async {
        final service = _FakeSavedPasswordService()
          ..stored = const [
            SavedPassword(
              id: 5,
              serviceName: 'GitHub',
              username: 'mario.rossi',
              password: 'Secret!',
              createdAt: '2026-12-06T11:00:00Z',
            ),
          ];
        final controller = SavedPasswordsController(
          service: service,
          ownsService: true,
        );

        await controller.loadSavedPasswords();
        await controller.toggleSelectItem(5);

        final deleted = await controller.deleteSavedPassword(5);
        expect(deleted, isTrue);
        expect(service.deleteCalls, [5]);
        expect(controller.items, isEmpty);
        expect(controller.selectedItemId, isNull);

        controller.dispose();
        expect(service.disposed, isTrue);
      },
    );

    test(
      'searches saved passwords, preserves query on reload, and clears search',
      () async {
        final service = _FakeSavedPasswordService()
          ..stored = const [
            SavedPassword(
              id: 2,
              serviceName: 'GitHub',
              username: 'mario.rossi',
              password: 'SecretGitHubPassword!',
              createdAt: '2026-12-06T11:30:00Z',
            ),
            SavedPassword(
              id: 1,
              serviceName: 'Gmail',
              username: 'anna.bianchi',
              password: 'SecretGmailPassword!',
              createdAt: '2026-12-06T11:00:00Z',
            ),
          ];
        final controller = SavedPasswordsController(service: service);

        expect(controller.searchQuery, isEmpty);
        expect(controller.hasActiveSearch, isFalse);

        await controller.searchSavedPasswords('  git  ');
        expect(controller.searchQuery, '  git  ');
        expect(controller.hasActiveSearch, isTrue);
        expect(service.fetchAllCalls, ['git']);
        expect(controller.items.map((item) => item.serviceName), ['GitHub']);

        // Reload respects active search query.
        await controller.loadSavedPasswords();
        expect(service.fetchAllCalls, ['git', 'git']);
        expect(controller.items.map((item) => item.serviceName), ['GitHub']);

        // Clearing search reloads full list without search query.
        await controller.clearSearch();
        expect(controller.searchQuery, isEmpty);
        expect(controller.hasActiveSearch, isFalse);
        expect(service.fetchAllCalls, ['git', 'git', null]);
        expect(controller.items, hasLength(2));

        controller.dispose();
      },
    );

    test(
      'keeps latest search result when an older request finishes later',
      () async {
        final firstCompleter = Completer<List<SavedPassword>>();
        final secondCompleter = Completer<List<SavedPassword>>();
        final service = _FakeSavedPasswordService()
          ..onFetchAll = (search) {
            if (search == 'git') {
              return firstCompleter.future;
            }
            return secondCompleter.future;
          };

        final controller = SavedPasswordsController(service: service);

        final firstFuture = controller.searchSavedPasswords('git');
        final secondFuture = controller.searchSavedPasswords('gmail');

        expect(controller.isLoadingList, isTrue);

        // Second (newer) request finishes first.
        secondCompleter.complete(const [
          SavedPassword(
            id: 1,
            serviceName: 'Gmail',
            username: 'anna.bianchi',
            password: 'SecretGmailPassword!',
            createdAt: '2026-12-06T11:00:00Z',
          ),
        ]);
        await secondFuture;

        expect(controller.isLoadingList, isFalse);
        expect(controller.items.map((item) => item.serviceName), ['Gmail']);

        // First (stale) request finishes afterward and must be ignored.
        firstCompleter.complete(const [
          SavedPassword(
            id: 2,
            serviceName: 'GitHub',
            username: 'mario.rossi',
            password: 'SecretGitHubPassword!',
            createdAt: '2026-12-06T11:30:00Z',
          ),
        ]);
        await firstFuture;

        expect(controller.isLoadingList, isFalse);
        expect(controller.items.map((item) => item.serviceName), ['Gmail']);
        expect(controller.listErrorMessage, isNull);

        controller.dispose();
      },
    );

    test(
      'ignores stale search error when a newer request is still active or completed',
      () async {
        final firstCompleter = Completer<List<SavedPassword>>();
        final secondCompleter = Completer<List<SavedPassword>>();
        final service = _FakeSavedPasswordService()
          ..onFetchAll = (search) {
            if (search == 'slow') {
              return firstCompleter.future;
            }
            return secondCompleter.future;
          };

        final controller = SavedPasswordsController(service: service);

        final firstFuture = controller.searchSavedPasswords('slow');
        final secondFuture = controller.searchSavedPasswords('fast');

        // Stale request fails while newer request is still in flight.
        firstCompleter.completeError(
          const SavedPasswordException('Stale error', statusCode: 400),
        );
        await firstFuture;

        expect(controller.isLoadingList, isTrue);
        expect(controller.listErrorMessage, isNull);

        secondCompleter.complete(const []);
        await secondFuture;

        expect(controller.isLoadingList, isFalse);
        expect(controller.listErrorMessage, isNull);

        controller.dispose();
      },
    );

    test('surfaces backend 400 error on invalid search query', () async {
      final service = _FakeSavedPasswordService()
        ..nextError = const SavedPasswordException(
          'Search query exceeds 100 characters.',
          statusCode: 400,
        );
      final controller = SavedPasswordsController(service: service);

      await controller.searchSavedPasswords('a' * 101);

      expect(controller.isLoadingList, isFalse);
      expect(
        controller.listErrorMessage,
        'Search query exceeds 100 characters.',
      );

      controller.dispose();
    });

    test(
      'savePassword only adds saved entry to items when it matches active search',
      () async {
        final service = _FakeSavedPasswordService()
          ..stored = const [
            SavedPassword(
              id: 1,
              serviceName: 'GitHub',
              username: 'mario.rossi',
              password: 'SecretGitHubPassword!',
              createdAt: '2026-12-06T11:00:00Z',
            ),
          ];
        final controller = SavedPasswordsController(service: service);

        await controller.searchSavedPasswords('git');
        expect(controller.items.map((item) => item.serviceName), ['GitHub']);

        // Non-matching item is saved on backend but does not pollute filtered list.
        final savedNonMatching = await controller.savePassword(
          serviceName: 'Netflix',
          username: 'luca',
          password: 'NetflixPassword1!',
        );
        expect(savedNonMatching, isTrue);
        expect(controller.items.map((item) => item.serviceName), ['GitHub']);

        // Matching item is immediately visible in the filtered list.
        final savedMatching = await controller.savePassword(
          serviceName: 'GitLab',
          username: 'anna',
          password: 'GitLabPassword1!',
        );
        expect(savedMatching, isTrue);
        expect(controller.items.map((item) => item.serviceName), [
          'GitLab',
          'GitHub',
        ]);

        // Matching item via notes is immediately visible in the filtered list.
        final savedMatchingByNotes = await controller.savePassword(
          serviceName: 'Bitbucket',
          username: 'paolo',
          password: 'BitbucketPassword1!',
          notes: 'Repository git aziendale',
        );
        expect(savedMatchingByNotes, isTrue);
        expect(controller.items.map((item) => item.serviceName), [
          'Bitbucket',
          'GitLab',
          'GitHub',
        ]);

        controller.dispose();
      },
    );

    test(
      'validates empty fields in edit mode without sending PUT request',
      () async {
        final service = _FakeSavedPasswordService()
          ..stored = const [
            SavedPassword(
              id: 1,
              serviceName: 'GitHub',
              username: 'mario.rossi',
              password: 'OldPassword1!',
              createdAt: '2026-12-06T11:00:00Z',
            ),
          ];
        final controller = SavedPasswordsController(service: service);

        await controller.loadSavedPasswords();
        await controller.toggleSelectItem(1);
        controller.startEditingSelected();
        expect(controller.isEditingSelected, isTrue);

        // Empty serviceName
        var updated = await controller.updateSelectedSavedPassword(
          serviceName: '   ',
          username: 'mario.rossi',
          password: 'OldPassword1!',
        );
        expect(updated, isFalse);
        expect(controller.editErrorMessage, AppStrings.editValidationError);
        expect(controller.isEditingSelected, isTrue);
        expect(service.updateCalls, isEmpty);

        // Clearing error on input change keeps edit mode active.
        controller.clearEditError();
        expect(controller.editErrorMessage, isNull);
        expect(controller.isEditingSelected, isTrue);

        // Empty username
        updated = await controller.updateSelectedSavedPassword(
          serviceName: 'GitHub',
          username: '',
          password: 'OldPassword1!',
        );
        expect(updated, isFalse);
        expect(controller.editErrorMessage, AppStrings.editValidationError);
        expect(service.updateCalls, isEmpty);

        // Empty password
        updated = await controller.updateSelectedSavedPassword(
          serviceName: 'GitHub',
          username: 'mario.rossi',
          password: '   ',
        );
        expect(updated, isFalse);
        expect(controller.editErrorMessage, AppStrings.editValidationError);
        expect(service.updateCalls, isEmpty);

        controller.dispose();
      },
    );

    test(
      'updates selected item via PUT, refreshes items and detail, and exits edit mode while staying expanded',
      () async {
        final service = _FakeSavedPasswordService()
          ..stored = const [
            SavedPassword(
              id: 2,
              serviceName: 'GitHub',
              username: 'mario.rossi',
              password: 'OldPassword1!',
              createdAt: '2026-12-06T11:30:00Z',
            ),
            SavedPassword(
              id: 1,
              serviceName: 'Gmail',
              username: 'anna.bianchi',
              password: 'GmailPassword1!',
              createdAt: '2026-12-06T11:00:00Z',
            ),
          ];
        final controller = SavedPasswordsController(service: service);

        await controller.loadSavedPasswords();
        await controller.toggleSelectItem(2);
        controller.startEditingSelected();

        final result = await controller.updateSelectedSavedPassword(
          serviceName: '  GitHub Work  ',
          username: '  mario.work  ',
          password: 'NewPassword99!',
          notes: '  Account principale  ',
        );

        expect(result, isTrue);
        expect(service.updateCalls, [
          (
            id: 2,
            serviceName: 'GitHub Work',
            username: 'mario.work',
            password: 'NewPassword99!',
            notes: 'Account principale',
          ),
        ]);
        expect(controller.isEditingSelected, isFalse);
        expect(controller.isUpdating, isFalse);
        expect(controller.editErrorMessage, isNull);
        expect(controller.selectedItemId, 2);
        expect(controller.selectedDetail?.serviceName, 'GitHub Work');
        expect(controller.selectedDetail?.username, 'mario.work');
        expect(controller.selectedDetail?.password, 'NewPassword99!');
        expect(controller.selectedDetail?.notes, 'Account principale');
        expect(controller.items.first.serviceName, 'GitHub Work');
        expect(controller.items.first.username, 'mario.work');
        expect(controller.items.first.notes, 'Account principale');

        // Clearing notes in edit mode sends null and clears stored notes.
        controller.startEditingSelected();
        final cleared = await controller.updateSelectedSavedPassword(
          serviceName: 'GitHub Work',
          username: 'mario.work',
          password: 'NewPassword99!',
          notes: '   ',
        );

        expect(cleared, isTrue);
        expect(service.updateCalls.last.notes, isNull);
        expect(controller.selectedDetail?.notes, isNull);
        expect(controller.items.first.notes, isNull);

        controller.dispose();
      },
    );

    test(
      'keeps edit mode open and exposes error message on PUT API failure',
      () async {
        final service = _FakeSavedPasswordService()
          ..stored = const [
            SavedPassword(
              id: 1,
              serviceName: 'GitHub',
              username: 'mario.rossi',
              password: 'OldPassword1!',
              createdAt: '2026-12-06T11:00:00Z',
            ),
          ];
        final controller = SavedPasswordsController(service: service);

        await controller.loadSavedPasswords();
        await controller.toggleSelectItem(1);
        controller.startEditingSelected();

        service.nextError = const SavedPasswordException(
          'Saved password not found.',
          statusCode: 404,
        );

        final result = await controller.updateSelectedSavedPassword(
          serviceName: 'GitHub Updated',
          username: 'mario.updated',
          password: 'NewPassword1!',
        );

        expect(result, isFalse);
        expect(controller.isEditingSelected, isTrue);
        expect(controller.isUpdating, isFalse);
        expect(controller.editErrorMessage, 'Saved password not found.');
        expect(controller.selectedDetail?.serviceName, 'GitHub');

        controller.dispose();
      },
    );

    test(
      'exits edit mode cleanly on cancel, selecting another item, collapsing, reloading, or deleting',
      () async {
        final service = _FakeSavedPasswordService()
          ..stored = const [
            SavedPassword(
              id: 2,
              serviceName: 'GitHub',
              username: 'mario.rossi',
              password: 'GitHubPassword1!',
              createdAt: '2026-12-06T11:30:00Z',
            ),
            SavedPassword(
              id: 1,
              serviceName: 'Gmail',
              username: 'anna.bianchi',
              password: 'GmailPassword1!',
              createdAt: '2026-12-06T11:00:00Z',
            ),
          ];
        final controller = SavedPasswordsController(service: service);

        await controller.loadSavedPasswords();
        await controller.toggleSelectItem(2);

        // Cancel editing
        controller.startEditingSelected();
        expect(controller.isEditingSelected, isTrue);
        controller.cancelEditing();
        expect(controller.isEditingSelected, isFalse);
        expect(controller.selectedItemId, 2);

        // Selecting another item exits edit mode
        controller.startEditingSelected();
        await controller.toggleSelectItem(1);
        expect(controller.isEditingSelected, isFalse);
        expect(controller.selectedItemId, 1);

        // Collapsing selected item exits edit mode
        controller.startEditingSelected();
        await controller.toggleSelectItem(1);
        expect(controller.isEditingSelected, isFalse);
        expect(controller.selectedItemId, isNull);

        // Reloading exits edit mode
        await controller.toggleSelectItem(2);
        controller.startEditingSelected();
        expect(controller.isEditingSelected, isTrue);
        await controller.loadSavedPasswords();
        expect(controller.isEditingSelected, isFalse);

        // Deleting selected item exits edit mode
        controller.startEditingSelected();
        expect(controller.isEditingSelected, isTrue);
        final deleted = await controller.deleteSavedPassword(2);
        expect(deleted, isTrue);
        expect(controller.isEditingSelected, isFalse);
        expect(controller.selectedItemId, isNull);

        controller.dispose();
      },
    );
  });
}
