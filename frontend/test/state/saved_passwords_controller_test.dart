import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/core/constants/app_strings.dart';
import 'package:frontend/models/saved_password.dart';
import 'package:frontend/services/saved_password_service.dart';
import 'package:frontend/state/saved_passwords_controller.dart';

class _FakeSavedPasswordService implements SavedPasswordService {
  List<SavedPassword> stored = [];
  SavedPasswordException? nextError;
  final List<SavePasswordRequest> saveCalls = [];
  final List<int> fetchByIdCalls = [];
  final List<int> deleteCalls = [];
  bool disposed = false;

  @override
  Future<List<SavedPassword>> fetchAll() async {
    if (nextError != null) {
      throw nextError!;
    }
    return List<SavedPassword>.from(stored);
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
      createdAt: '2026-12-06T11:00:00Z',
    );
    stored = [created, ...stored];
    return created;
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
  });
}
