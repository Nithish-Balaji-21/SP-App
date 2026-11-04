import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:state_pharmacy_app/models/bill.dart';
import 'package:state_pharmacy_app/models/master_data.dart';
import 'package:state_pharmacy_app/widgets/bill_card_widget.dart';

void main() {
  group('Model Serialization Tests', () {
    test('Bill model map conversion works', () {
      final bill = Bill(
        billNumber: '101',
        patientName: 'Test Patient',
        doctorName: 'Test Doctor',
        date: DateTime(2026, 3, 30),
        items: [
          BillItem(
            qty: 2,
            name: 'Dolo 650',
            batchEd: 'B123/027',
            rs: 45,
            paise: 50,
          ),
        ],
        totalPaise: 9100,
        createdAt: DateTime(2026, 3, 30, 10, 0, 0),
      );

      final map = bill.toMap();
      final rebuilt = Bill.fromMap(map);

      expect(rebuilt.billNumber, '101');
      expect(rebuilt.patientName, 'Test Patient');
      expect(rebuilt.doctorName, 'Test Doctor');
      expect(rebuilt.items.length, 1);
      expect(rebuilt.items.first.qty, 2);
      expect(rebuilt.items.first.rs, 45);
      expect(rebuilt.items.first.paise, 50);
      expect(rebuilt.totalPaise, 9100);
    });

    test('MedicineMaster calculations and mapping work', () {
      final master = MedicineMaster.fromMap({
        'id': 1,
        'name': 'Paracetamol 500',
        'batch_ed': 'B999/2027',
        'price_paise': 10000,
        'units_per_pack': 10,
        'stock_qty': 50,
        'low_stock_threshold': 15,
      });

      expect(master.id, 1);
      expect(master.name, 'Paracetamol 500');
      expect(master.rs, 100);
      expect(master.paise, 0);
      expect(master.unitPricePaise, 1000);
      expect(master.unitRs, 10);
      expect(master.unitPaise, 0);
      expect(master.stockQty, 50);
      expect(master.lowStockThreshold, 15);
    });
  });

  group('Widget Tests', () {
    testWidgets('BillCardWidget renders bill details properly', (WidgetTester tester) async {
      final bill = Bill(
        billNumber: 'BILL-42',
        patientName: 'John Doe',
        doctorName: 'Dr. Smith',
        date: DateTime(2026, 11, 4),
        items: [],
        totalPaise: 25000,
        createdAt: DateTime(2026, 11, 4),
      );

      bool tapped = false;
      bool longPressed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BillCardWidget(
              bill: bill,
              onTap: () => tapped = true,
              onLongPress: () => longPressed = true,
            ),
          ),
        ),
      );

      expect(find.text('Bill No: BILL-42'), findsOneWidget);
      expect(find.textContaining('John Doe'), findsOneWidget);
      expect(find.textContaining('04/11/2026'), findsOneWidget);
      expect(find.textContaining('250.00'), findsOneWidget);

      await tester.tap(find.byType(ListTile));
      expect(tapped, isTrue);

      await tester.longPress(find.byType(ListTile));
      expect(longPressed, isTrue);
    });
  });
}
