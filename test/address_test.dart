import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loop_and_lace/data/mock_data.dart';
import 'package:loop_and_lace/models/app_models.dart';
import 'package:loop_and_lace/models/user_address.dart';
import 'package:loop_and_lace/screens/customer/address_list_screen.dart';
import 'package:loop_and_lace/screens/customer/checkout_screen.dart';
import 'package:loop_and_lace/services/address_service.dart';

class InMemoryAddressStore implements AddressStore {
  final Map<String, Map<String, Map<String, dynamic>>> _data = {};
  final StreamController<String> _changes =
      StreamController<String>.broadcast();
  int _counter = 0;

  @override
  bool get isAvailable => true;

  Map<String, Map<String, dynamic>> _bucket(String uid) =>
      _data.putIfAbsent(uid, () => {});

  List<AddressRecord> _sortedRecords(String uid) {
    final entries = _bucket(uid)
        .entries
        .map((e) => AddressRecord(id: e.key, data: Map.from(e.value)))
        .toList();
    entries.sort((a, b) {
      final aDate = DateTime.tryParse('${a.data['createdAt'] ?? ''}');
      final bDate = DateTime.tryParse('${b.data['createdAt'] ?? ''}');
      if (aDate == null && bDate == null) return 0;
      if (aDate == null) return -1;
      if (bDate == null) return 1;
      return bDate.compareTo(aDate);
    });
    return entries;
  }

  @override
  Stream<List<AddressRecord>> watchAddresses(String uid) {
    return Stream<List<AddressRecord>>.multi((controller) {
      controller.add(_sortedRecords(uid));
      final sub = _changes.stream
          .where((id) => id == uid)
          .listen((_) => controller.add(_sortedRecords(uid)));
      controller.onCancel = sub.cancel;
    });
  }

  @override
  Future<List<AddressRecord>> listAddresses(String uid) async =>
      _sortedRecords(uid);

  @override
  Future<String> createAddress(
    String uid,
    Map<String, dynamic> data, {
    required bool clearOtherDefaults,
  }) async {
    final bucket = _bucket(uid);
    if (clearOtherDefaults) {
      for (final key in bucket.keys.toList()) {
        bucket[key] = {...bucket[key]!, 'isDefault': false};
      }
    }
    _counter++;
    final id = 'addr-$_counter';
    bucket[id] = Map<String, dynamic>.from(data);
    _changes.add(uid);
    return id;
  }

  @override
  Future<void> updateAddress(
    String uid,
    String addressId,
    Map<String, dynamic> data, {
    required bool clearOtherDefaults,
  }) async {
    final bucket = _bucket(uid);
    if (clearOtherDefaults) {
      for (final key in bucket.keys.toList()) {
        if (key != addressId) {
          bucket[key] = {...bucket[key]!, 'isDefault': false};
        }
      }
    }
    final existing = bucket[addressId] ?? <String, dynamic>{};
    bucket[addressId] = {...existing, ...data};
    _changes.add(uid);
  }

  @override
  Future<void> deleteAddress(String uid, String addressId) async {
    _bucket(uid).remove(addressId);
    _changes.add(uid);
  }

  @override
  Future<void> setDefaultAddress(
    String uid,
    String addressId, {
    required dynamic updatedAt,
  }) async {
    final bucket = _bucket(uid);
    for (final key in bucket.keys.toList()) {
      bucket[key] = {
        ...bucket[key]!,
        'isDefault': key == addressId,
        'updatedAt': updatedAt,
      };
    }
    _changes.add(uid);
  }
}

void main() {
  group('UserAddress model', () {
    test('toCreateMap and toUpdateMap preserve timestamps and floorNumber', () {
      const addr = UserAddress(
        id: 'a1',
        addressType: 'Studio',
        recipientName: 'Ayesha Noor',
        phone: '+92 300 1234567',
        streetAddress: 'House 12, Street 4',
        area: 'Gulberg III',
        city: 'Lahore',
        postalCode: '54660',
        floorNumber: '2nd Floor',
        isDefault: true,
      );

      final createMap = addr.toCreateMap(useServerTimestamp: false);
      expect(createMap['createdAt'], isNotNull);
      expect(createMap['updatedAt'], isNotNull);
      expect(createMap['floorNumber'], '2nd Floor');
      expect(createMap['addressType'], 'Studio');

      final updateMap = addr.toUpdateMap(useServerTimestamp: false);
      expect(updateMap.containsKey('createdAt'), isFalse);
      expect(updateMap['updatedAt'], isNotNull);
      expect(addr.fullAddress, contains('Floor 2nd Floor'));
    });
  });

  group('AddressService CRUD', () {
    test('creates, reads newest-first, prevents duplicates, updates, and deletes',
        () async {
      final store = InMemoryAddressStore();
      final service = AddressService(store: store, useServerTimestamps: false);
      const uid = 'user-1';

      // Create first address (auto-default)
      final id1 = await service.addAddress(
        uid: uid,
        address: const UserAddress(
          id: '',
          addressType: 'Home',
          recipientName: 'Zara Ahmed',
          phone: '+92 300 1112233',
          streetAddress: 'House 10, Block B',
          area: 'Model Town',
          city: 'Lahore',
          postalCode: '54700',
          floorNumber: 'Ground',
        ),
      );
      expect(id1, 'addr-1');

      await Future<void>.delayed(const Duration(milliseconds: 5));

      // Duplicate prevention
      expect(
        () => service.addAddress(
          uid: uid,
          address: const UserAddress(
            id: '',
            addressType: 'Work',
            recipientName: 'Zara',
            phone: '+92 300 1112233',
            streetAddress: '  house 10, block b ',
            area: 'model town',
            city: 'Lahore',
            postalCode: '54700',
            floorNumber: 'ground',
          ),
        ),
        throwsA(isA<AddressException>()),
      );

      // Create second address as new default
      final id2 = await service.addAddress(
        uid: uid,
        address: const UserAddress(
          id: '',
          addressType: 'Studio',
          recipientName: 'Zara Studio',
          phone: '+92 300 4445566',
          streetAddress: 'Plot 22, MM Alam Rd',
          area: 'Gulberg II',
          city: 'Lahore',
          postalCode: '54660',
          floorNumber: '3rd Floor',
          isDefault: true,
        ),
      );
      expect(id2, 'addr-2');

      // Read newest first
      final list = await service.watchAddresses(uid).first;
      expect(list.length, 2);
      expect(list.first.id, id2);
      expect(list.first.isDefault, isTrue);
      expect(list.last.isDefault, isFalse);

      // Update address
      await service.updateAddress(
        uid: uid,
        address: list.first.copyWith(
          recipientName: 'Zara Craft Studio',
          floorNumber: '4th Floor',
        ),
      );
      final updated = await service.watchAddresses(uid).first;
      expect(updated.first.recipientName, 'Zara Craft Studio');
      expect(updated.first.floorNumber, '4th Floor');

      // Delete address
      await service.deleteAddress(uid: uid, addressId: id1);
      final afterDelete = await service.watchAddresses(uid).first;
      expect(afterDelete.length, 1);
      expect(afterDelete.first.id, id2);
    });
  });

  group('AddressListScreen Widget CRUD', () {
    testWidgets(
        'supports real-time add, search, type filter, prefilled edit, and confirmed delete',
        (WidgetTester tester) async {
      final store = InMemoryAddressStore();
      final service = AddressService(store: store, useServerTimestamps: false);
      const uid = 'cust-addr-1';

      await service.addAddress(
        uid: uid,
        address: const UserAddress(
          id: '',
          addressType: 'Home',
          recipientName: 'Sana Khan',
          phone: '+92 300 1112233',
          streetAddress: 'House 5, Street 2',
          area: 'DHA Phase 5',
          city: 'Lahore',
          postalCode: '54810',
          floorNumber: '1st Floor',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AddressListScreen(
            uid: uid,
            initialRecipientName: 'Sana Khan',
            initialPhone: '+92 300 1112233',
            initialCity: 'Lahore',
            addressService: service,
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sana Khan'), findsOneWidget);
      expect(find.textContaining('Floor 1st Floor'), findsOneWidget);

      // Create new Studio address
      await tester.tap(find.text('Add New Address'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ChoiceChip, 'Studio').last);
      await tester.pumpAndSettle();

      final sheetFields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(sheetFields.at(0), 'Sana Studio');
      await tester.enterText(sheetFields.at(1), '+92 321 7654321');
      await tester.enterText(sheetFields.at(2), 'Office 8, Liberty Market');
      await tester.enterText(sheetFields.at(3), '3rd Floor');
      await tester.enterText(sheetFields.at(4), 'Gulberg III');

      final saveBtn = find.widgetWithText(ElevatedButton, 'Save Address');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Address added successfully!'), findsOneWidget);
      expect(find.text('Sana Studio'), findsOneWidget);

      // Filter by Studio type
      await tester.tap(find.widgetWithText(ChoiceChip, 'Studio').first);
      await tester.pumpAndSettle();
      expect(find.text('Sana Studio'), findsOneWidget);
      expect(find.text('Sana Khan'), findsNothing);

      // Reset filter to All & search
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Liberty');
      await tester.pumpAndSettle();
      expect(find.text('Sana Studio'), findsOneWidget);
      expect(find.text('Sana Khan'), findsNothing);

      // Clear search and previous SnackBar
      await tester.tap(find.byIcon(Icons.clear));
      ScaffoldMessenger.of(
        tester.element(find.byType(AddressListScreen)),
      ).clearSnackBars();
      await tester.pumpAndSettle();

      // Edit first card (newest first -> Sana Studio) using visible Edit button
      await tester.tap(find.text('Edit').first);
      await tester.pumpAndSettle();

      // Verify prefilled value & update
      expect(find.text('Office 8, Liberty Market'), findsOneWidget);
      final editFields = find.descendant(
        of: find.byType(BottomSheet),
        matching: find.byType(TextFormField),
      );
      await tester.enterText(editFields.at(0), 'Sana Yarn Studio');
      final updateBtn = find.widgetWithText(ElevatedButton, 'Update Address');
      await tester.ensureVisible(updateBtn);
      await tester.tap(updateBtn);
      await tester.pumpAndSettle();

      expect(find.text('Address updated successfully!'), findsOneWidget);
      expect(find.text('Sana Yarn Studio'), findsOneWidget);

      // Clear previous SnackBar so the delete confirmation SnackBar displays immediately
      ScaffoldMessenger.of(
        tester.element(find.byType(AddressListScreen)),
      ).clearSnackBars();
      await tester.pumpAndSettle();

      // Delete with confirmation dialog using visible Delete button
      await tester.tap(find.text('Delete').first);
      await tester.pumpAndSettle();

      expect(find.text('Delete Address'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.widgetWithText(TextButton, 'Delete'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Address deleted successfully!'), findsOneWidget);
      expect(find.text('Sana Yarn Studio'), findsNothing);
    });

    testWidgets(
        'CheckoutScreen syncs with default and edited addresses in real time',
        (WidgetTester tester) async {
      final store = InMemoryAddressStore();
      final service = AddressService(store: store, useServerTimestamps: false);
      const uid = 'checkout-user-1';

      final id1 = await service.addAddress(
        uid: uid,
        address: const UserAddress(
          id: '',
          addressType: 'Home',
          recipientName: 'Sana Khan',
          phone: '+92 300 1112233',
          streetAddress: 'House 5, Street 2',
          area: 'DHA Phase 5',
          city: 'Lahore',
          postalCode: '54810',
          isDefault: true,
        ),
      );

      final id2 = await service.addAddress(
        uid: uid,
        address: const UserAddress(
          id: '',
          addressType: 'Studio',
          recipientName: 'Sana Studio',
          phone: '+92 321 9998877',
          streetAddress: 'Plot 12, MM Alam Rd',
          area: 'Gulberg III',
          city: 'Lahore',
          postalCode: '54660',
          isDefault: false,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: CheckoutScreen(
            cartItems: [CartItem(product: MockData.products.first, quantity: 1)],
            uid: uid,
            addressService: service,
            onOrderPlaced: () {},
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default address is displayed initially
      expect(find.text('Sana Khan'), findsOneWidget);
      expect(find.textContaining('House 5, Street 2'), findsOneWidget);

      // Setting another address as default updates Checkout in real time
      await service.setDefaultAddress(uid: uid, addressId: id2);
      await tester.pumpAndSettle();

      expect(find.text('Sana Studio'), findsOneWidget);
      expect(find.textContaining('Plot 12, MM Alam Rd'), findsOneWidget);

      // Editing the active address updates Checkout in real time
      await service.updateAddress(
        uid: uid,
        address: UserAddress(
          id: id2,
          addressType: 'Studio',
          recipientName: 'Sana Craft Studio',
          phone: '+92 321 9998877',
          streetAddress: 'Plot 12, MM Alam Rd',
          area: 'Gulberg III',
          city: 'Lahore',
          postalCode: '54660',
          isDefault: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sana Craft Studio'), findsOneWidget);

      // User can also switch back to Home via the Change picker
      await tester.tap(find.text('Change'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Sana Khan').last);
      await tester.pumpAndSettle();

      expect(find.text('Sana Khan'), findsOneWidget);
      expect(id1, isNotEmpty);
    });
  });
}
