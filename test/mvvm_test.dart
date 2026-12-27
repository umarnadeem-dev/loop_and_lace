import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_and_lace/models/user_profile.dart';
import 'package:loop_and_lace/screens/vendor/studio_profile_screen.dart';
import 'package:loop_and_lace/services/address_service.dart';
import 'package:loop_and_lace/services/auth_service.dart';
import 'package:loop_and_lace/services/image_upload_service.dart';
import 'package:loop_and_lace/services/user_profile_service.dart';
import 'package:loop_and_lace/utils/screen_catalog.dart';
import 'package:loop_and_lace/viewmodels/customer_account_viewmodels.dart';
import 'package:loop_and_lace/viewmodels/photo_picker_viewmodel.dart';
import 'package:loop_and_lace/viewmodels/shell_viewmodels.dart';
import 'package:loop_and_lace/viewmodels/vendor_viewmodels.dart';

import 'address_test.dart' show InMemoryAddressStore;
import 'auth_test.dart' show FakeFirebaseAuth, FakeUser;
import 'user_profile_test.dart' show InMemoryUserProfileStore;

class _FailingUploads extends ImageUploadService {
  @override
  Future<List<String>> pickImages({int limit = 1}) async =>
      throw const ImageUploadException('Too large');
}

List<File> _dartFiles(String folder) => Directory(folder)
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'))
    .toList();

InMemoryUserProfileStore _storeWithStudio() => InMemoryUserProfileStore()
  ..vendors['v1'] = {
    'uid': 'v1',
    'name': 'Old Studio',
    'bio': 'Handmade bags',
    'location': 'Lahore',
    'status': 'Active',
  };

VendorApplication _studio(InMemoryUserProfileStore store) =>
    VendorApplication.fromMap(store.vendors['v1']!, uid: 'v1');

void main() {
  group('MVVM layers', () {
    test('Views never reach services, Firebase or data streams directly', () {
      final forbidden = RegExp(
        r'Service\.instance|[sS]ervice\)?\??\.\w+\(|Firebase(Auth|Firestore)\.'
        r'|\.listen\(|StreamBuilder|FutureBuilder|on \w+Exception',
      );
      final offenders = [
        for (final file in [
          ..._dartFiles('lib/screens'),
          ..._dartFiles('lib/widgets'),
        ])
          for (final match in forbidden.allMatches(file.readAsStringSync()))
            '${file.path}: ${match[0]}',
      ];
      expect(offenders, isEmpty);
    });

    test('ViewModels never depend on widgets or screens', () {
      final forbidden = RegExp(
        r'flutter/(material|widgets|cupertino)\.dart|BuildContext'
        r'|\.\./(screens|widgets)/',
      );
      final offenders = [
        for (final file in _dartFiles('lib/viewmodels'))
          if (forbidden.hasMatch(file.readAsStringSync())) file.path,
      ];
      expect(offenders, isEmpty);
    });
  });

  test('StudioProfileViewModel saves the studio and reports errors', () async {
    final store = _storeWithStudio();
    final viewModel = StudioProfileViewModel(
      studio: _studio(store),
      userProfileService: UserProfileService(store: store),
    );
    addTearDown(viewModel.dispose);

    expect(
      await viewModel.save(studioName: '', bio: 'x', location: 'y'),
      isNotNull,
    );
    expect(store.vendors['v1']!['name'], 'Old Studio');

    expect(
      await viewModel.save(
        studioName: 'New Studio',
        bio: 'Handmade bags',
        location: 'Karachi',
      ),
      isNull,
    );
    expect(store.vendors['v1']!['name'], 'New Studio');
    expect(viewModel.isSaving, isFalse);
  });

  testWidgets('the studio screen saves through its ViewModel', (tester) async {
    final store = _storeWithStudio();
    await tester.pumpWidget(
      MaterialApp(
        home: StudioProfileScreen(
          studio: _studio(store),
          userProfileService: UserProfileService(store: store),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).first, 'Rose Studio');
    await tester.tap(find.text('Save Studio'));
    await tester.pumpAndSettle();
    expect(store.vendors['v1']!['name'], 'Rose Studio');
  });

  test('VendorApplicationViewModel submits a pending application', () async {
    final store = InMemoryUserProfileStore();
    final viewModel = VendorApplicationViewModel(
      uid: 'c1',
      userProfileService: UserProfileService(store: store),
    );
    addTearDown(viewModel.dispose);
    expect(
      await viewModel.submit(
        studioName: 'Sage Studio',
        bio: 'Cozy cardigans',
        location: 'Lahore',
      ),
      isTrue,
    );
    expect(store.vendors['c1']!['status'], 'Pending');
  });

  test('AddressFormViewModel adds an address with the chosen options', () async {
    final service = AddressService(store: InMemoryAddressStore());
    final viewModel = AddressFormViewModel(
      uid: 'c1',
      initialCity: 'Lahore',
      addressService: service,
    );
    addTearDown(viewModel.dispose);
    viewModel.selectCity('Karachi');
    expect(
      await viewModel.save(
        recipientName: 'Ayesha',
        phone: '03001234567',
        streetAddress: 'House 12, Street 4',
        area: 'Clifton',
        postalCode: '75600',
        floorNumber: '',
      ),
      isTrue,
    );
    final saved = await service.watchAddresses('c1').first;
    expect(saved.single.city, 'Karachi');
  });

  test('PhotoPickerViewModel shows why an upload failed', () async {
    final viewModel = PhotoPickerViewModel(
      imageUploadService: _FailingUploads(),
    );
    expect(await viewModel.upload(), isNull);
    expect(viewModel.errorMessage, 'Too large');
    expect(viewModel.isUploading, isFalse);

    // Closing the sheet during an upload must not throw.
    final pending = viewModel.upload();
    viewModel.dispose();
    await pending;
  });

  test('AuthGateViewModel follows the session and the profile role', () async {
    final store = InMemoryUserProfileStore()
      ..users['a1'] = {
        'uid': 'a1',
        'name': 'Admin',
        'email': 'admin@example.com',
        'role': 'admin',
      };
    final viewModel = AuthGateViewModel(
      authService: AuthService(
        firebaseAuth: FakeFirebaseAuth(
          initialUser: FakeUser(uid: 'a1', email: 'admin@example.com'),
        ),
      ),
      userProfileService: UserProfileService(store: store),
    );
    addTearDown(viewModel.dispose);
    expect(viewModel.isLoading, isTrue);
    await pumpEventQueue();
    expect(viewModel.isLoading, isFalse);
    expect(viewModel.profile?.role, AppRole.admin);

    expect(await viewModel.signOut(), isNull);
    await pumpEventQueue();
    expect(viewModel.user, isNull);
    expect(viewModel.profile, isNull);
  });
}
