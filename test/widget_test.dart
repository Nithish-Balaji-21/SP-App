import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:state_pharmacy_app/models/bill.dart';
import 'package:state_pharmacy_app/models/master_data.dart';
import 'package:state_pharmacy_app/models/store_info.dart';
import 'package:state_pharmacy_app/screens/home_screen.dart';
import 'package:state_pharmacy_app/screens/settings_screen.dart';
import 'package:state_pharmacy_app/utils/pdf_generator.dart';
import 'package:state_pharmacy_app/widgets/medicine_row_widget.dart';

void main() {
  group('Simplified Bill Model Tests', () {
    test('Bill and BillItem serialization with direct whole rupee amounts works', () {
      final bill = Bill(
        billNumber: '101',
        patientName: 'Karthik',
        doctorName: 'Dr. R. Kumar, MBBS',
        date: DateTime(2026, 11, 30),
        items: [
          BillItem(
            qty: 30,
            name: 'Tab Floxip 250',
            batchEd: 'B101',
            amount: 150,
          ),
          BillItem(
            qty: 1,
            name: 'Omni Gel',
            batchEd: 'G202',
            amount: 95,
          ),
        ],
        totalAmount: 245,
        createdAt: DateTime(2026, 11, 30, 10, 0, 0),
      );

      final map = bill.toMap();
      final rebuilt = Bill.fromMap(map);

      expect(rebuilt.billNumber, '101');
      expect(rebuilt.patientName, 'Karthik');
      expect(rebuilt.doctorName, 'Dr. R. Kumar, MBBS');
      expect(rebuilt.items.length, 2);
      expect(rebuilt.items[0].qty, 30);
      expect(rebuilt.items[0].name, 'Tab Floxip 250');
      expect(rebuilt.items[0].batchEd, 'B101');
      expect(rebuilt.items[0].amount, 150);
      expect(rebuilt.items[1].amount, 95);
      expect(rebuilt.totalAmount, 245);
    });

    test('MedicineMaster serialization works with name only', () {
      final med = MedicineMaster(id: 1, name: 'Dolo 650');
      final map = med.toMap();
      final rebuilt = MedicineMaster.fromMap(map);

      expect(rebuilt.id, 1);
      expect(rebuilt.name, 'Dolo 650');
    });

    test('Batch No and ED formatting splits after space, hyphen, or slash for both m/y and d/m/y', () {
      // d/m/y format with space
      expect(BillItem.formatBatchEd('B11 13/2/28'), 'B11\n13/2/28');
      expect(BillItem.formatBatchEd('B100 15/08/2026'), 'B100\n15/08/2026');

      // Hyphen separated (with and without space)
      expect(BillItem.formatBatchEd('B11-13/2/28'), 'B11\n13/2/28');
      expect(BillItem.formatBatchEd('B11 - 13/2/28'), 'B11\n13/2/28');
      expect(BillItem.formatBatchEd('B100-12/28'), 'B100\n12/28');
      expect(BillItem.formatBatchEd('B100 - 12/28'), 'B100\n12/28');
      expect(BillItem.formatBatchEd('B-100-12/28'), 'B-100\n12/28');
      expect(BillItem.formatBatchEd('B100-12-28'), 'B100\n12-28');
      expect(BillItem.formatBatchEd('B11-13-2-28'), 'B11\n13-2-28');

      // m/y format with space
      expect(BillItem.formatBatchEd('B100 12/28'), 'B100\n12/28');
      expect(BillItem.formatBatchEd('B10 09/26'), 'B10\n09/26');
      expect(BillItem.formatBatchEd('102 04/26'), '102\n04/26');

      // Comma or slash separated
      expect(BillItem.formatBatchEd('B100, 13/2/28'), 'B100\n13/2/28');
      expect(BillItem.formatBatchEd('B100/13/2/28'), 'B100\n13/2/28');

      // Only batch without ED
      expect(BillItem.formatBatchEd('B100'), 'B100');

      // Long batch numbers (up to 15 chars)
      expect(
        BillItem.formatBatchEd('B12345678901234 23/03/28'),
        'B12345678901234\n23/03/28',
      );
      expect(
        BillItem.formatBatchEd('B12345678901234-12/28'),
        'B12345678901234\n12/28',
      );
    });

    test('Booklet PDF ordering sorts bills ascending so bill 1 is first', () {
      final descBills = List.generate(
        6,
        (i) => Bill(
          id: 6 - i,
          billNumber: '${6 - i}',
          patientName: 'P${6 - i}',
          doctorName: 'Dr. A',
          date: DateTime(2026, 12, 2),
          items: [BillItem(qty: 1, name: 'Med', batchEd: 'B1', amount: 10)],
          totalAmount: 10,
          createdAt: DateTime(2026, 12, 2, 10, 6 - i),
        ),
      );
      final ordered = PdfGenerator.orderedForBooklet(descBills);
      expect(ordered.map((b) => b.billNumber).toList(), ['1', '2', '3', '4', '5', '6']);
    });

    test('StoreInfo serialization and default values work', () {
      const info = StoreInfo();
      expect(info.shopName, 'STATE PHARMACY');
      expect(info.phone, '+91 9865605061');

      final custom = info.copyWith(shopName: 'CITY PHARMA', phone: '9999999999');
      final map = custom.toMap();
      final rebuilt = StoreInfo.fromMap(map);

      expect(rebuilt.shopName, 'CITY PHARMA');
      expect(rebuilt.phone, '9999999999');
      expect(rebuilt.address, info.address);
      expect(rebuilt.dlNo, info.dlNo);
    });

    test('Bill preserves its own StoreInfo snapshot independently of store updates', () {
      final oldStore = const StoreInfo(
        shopName: 'ORIGINAL PHARMACY',
        phone: '1111111111',
      );
      final pastBill = Bill(
        billNumber: '1',
        patientName: 'Ravi',
        doctorName: 'Dr. Kumar',
        date: DateTime(2026, 1, 1),
        items: [
          BillItem(qty: 10, name: 'Dolo 650', batchEd: 'B1', amount: 30),
        ],
        totalAmount: 30,
        createdAt: DateTime(2026, 1, 1),
        storeInfo: oldStore,
      );

      final map = pastBill.toMap();
      final loadedBill = Bill.fromMap(map);

      // Verify the past bill retains its original snapshot
      expect(loadedBill.storeInfo?.shopName, 'ORIGINAL PHARMACY');
      expect(loadedBill.storeInfo?.phone, '1111111111');
    });

    test('Older legacy bill without store_info column defaults safely', () {
      final legacyMap = {
        'id': 1,
        'bill_number': '5',
        'patient_name': 'Suresh',
        'doctor_name': 'Dr. Vasanthi',
        'date': '2026-02-15',
        'items': '[]',
        'total_amount': 100,
        'created_at': '2026-02-15T10:00:00.000',
        // store_info omitted as in legacy DBs
      };

      final legacyBill = Bill.fromMap(legacyMap);
      expect(legacyBill.storeInfo?.shopName, 'STATE PHARMACY');
      expect(legacyBill.storeInfo?.phone, '+91 9865605061');
    });
  });

  group('MedicineRowWidget Direct Amount Test', () {
    testWidgets('Chemist can enter direct line amount without forced multiplication', (
      WidgetTester tester,
    ) async {
      BillItem currentItem = BillItem(
        qty: 30,
        name: 'Dolo 650',
        batchEd: 'B102',
        amount: 0,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return MedicineRowWidget(
                  index: 0,
                  item: currentItem,
                  medicineOptions: const ['Dolo 650', 'Paracetamol 500'],
                  onChanged: (updated) {
                    setState(() => currentItem = updated);
                  },
                  onDelete: () {},
                );
              },
            ),
          ),
        ),
      );

      // Verify initial fields
      expect(find.text('30'), findsOneWidget);
      expect(find.text('Dolo 650'), findsOneWidget);

      // Enter direct line amount 120
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Amount (₹)'),
        '120',
      );
      await tester.pump();

      expect(currentItem.amount, 120);
    });
  });

  group('HomeScreen Tests', () {
    testWidgets('Renders clean cards without date, subtitles, or bottom navigation bar', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: HomeScreen(),
        ),
      );

      // Verify titles are present
      expect(find.text('STATE PHARMACY'), findsOneWidget);
      expect(find.text('New Bill'), findsOneWidget);
      expect(find.text('Bill Booklet'), findsOneWidget);
      expect(find.text('Settings'), findsOneWidget);

      // Verify subtitles are gone
      expect(find.textContaining('Create a cash bill'), findsNothing);
      expect(find.textContaining('View created bills'), findsNothing);
      expect(find.textContaining('1000+ Medicine Names'), findsNothing);

      // Verify bottomNavigationBar is removed
      expect(find.byType(BottomNavigationBar), findsNothing);
    });
  });

  group('SettingsScreen Tests', () {
    testWidgets('Renders 4 tabs with icons and without individual delete icons', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: SettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Settings title is present
      expect(find.text('Settings'), findsOneWidget);

      // Verify Tab icons
      expect(find.byIcon(Icons.people_alt), findsOneWidget);
      expect(find.byIcon(Icons.medical_services), findsOneWidget);
      expect(find.byIcon(Icons.medication), findsOneWidget);
      expect(find.byIcon(Icons.storefront), findsOneWidget);

      // Verify no individual delete icons are present in normal mode
      expect(find.byIcon(Icons.delete_outline), findsNothing);
    });
  });
}
