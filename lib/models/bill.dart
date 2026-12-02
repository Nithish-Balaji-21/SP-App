import 'dart:convert';

import 'store_info.dart';

class BillItem {
  BillItem({
    required this.qty,
    required this.name,
    required this.batchEd,
    required this.amount,
  });

  final int qty;
  final String name;
  final String batchEd;
  final int amount; // Whole Rupees directly entered by the chemist

  BillItem copyWith({
    int? qty,
    String? name,
    String? batchEd,
    int? amount,
  }) {
    return BillItem(
      qty: qty ?? this.qty,
      name: name ?? this.name,
      batchEd: batchEd ?? this.batchEd,
      amount: amount ?? this.amount,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'qty': qty,
      'name': name,
      'batch_ed': batchEd,
      'amount': amount,
    };
  }

  factory BillItem.fromJson(Map<String, dynamic> map) {
    // Fallback support for older schema with 'rs' and 'paise'
    int resolvedAmount = (map['amount'] as num?)?.toInt() ?? 0;
    if (resolvedAmount == 0 && map['rs'] != null) {
      resolvedAmount = (map['rs'] as num?)?.toInt() ?? 0;
    }
    return BillItem(
      qty: (map['qty'] as num?)?.toInt() ?? 1,
      name: (map['name'] as String? ?? '').trim(),
      batchEd: (map['batch_ed'] as String? ?? '').trim(),
      amount: resolvedAmount,
    );
  }

  /// Formatted batch & expiry date ensuring ED (m/y or d/m/y) separated by space, hyphen, or slash is on a new line
  /// (e.g. "B11 13/2/28" -> "B11\n13/2/28", "B11-13/2/28" -> "B11\n13/2/28", "B100-12/28" -> "B100\n12/28")
  String get displayBatchEd => formatBatchEd(batchEd);

  static String formatBatchEd(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return '';
    if (text.contains('\n')) return text;

    // Pattern 1: Batch followed by space, hyphen, comma, or slash, and then a date (d/m/y or m/y)
    // Matches e.g. "B11 13/2/28", "B11-13/2/28", "B11 - 13/2/28", "B100-12/28", "B100 12/28", "B100/12/28"
    final dateMatch = RegExp(
      r'^(.*?)\s*[-/, ]\s*((\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4})|(\d{1,2}[/.-]\d{2,4})|((?:JAN|FEB|MAR|APR|MAY|JUN|JUL|AUG|SEP|OCT|NOV|DEC)[/.-]?\d{2,4}))$',
      caseSensitive: false,
    ).firstMatch(text);

    if (dateMatch != null) {
      final batch = dateMatch.group(1)?.trim() ?? '';
      final date = dateMatch.group(2)?.trim() ?? '';
      if (batch.isNotEmpty && date.isNotEmpty) {
        return '$batch\n$date';
      }
    }

    // Pattern 2: Fallback to space separation (e.g. "B100 1228")
    final spaceIndex = text.indexOf(' ');
    if (spaceIndex != -1) {
      final batch = text.substring(0, spaceIndex).trim();
      final date = text
          .substring(spaceIndex + 1)
          .replaceFirst(RegExp(r'^[-/,]\s*'), '')
          .trim();
      if (batch.isNotEmpty && date.isNotEmpty) {
        return '$batch\n$date';
      }
    }

    // Pattern 3: Fallback to hyphen separation without spaces (e.g. "B100-1228")
    final hyphenMatch = RegExp(
      r'^([A-Z0-9]+)-([A-Z0-9/.]+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (hyphenMatch != null) {
      final b = hyphenMatch.group(1)?.trim() ?? '';
      final d = hyphenMatch.group(2)?.trim() ?? '';
      if (b.isNotEmpty && d.isNotEmpty) {
        return '$b\n$d';
      }
    }

    return text;
  }
}

class Bill {
  Bill({
    this.id,
    required this.billNumber,
    required this.patientName,
    required this.doctorName,
    required this.date,
    required this.items,
    required this.totalAmount,
    required this.createdAt,
    this.storeInfo,
  });

  final int? id;
  final String billNumber;
  final String patientName;
  final String doctorName;
  final DateTime date;
  final List<BillItem> items;
  final int totalAmount; // Total sum in whole Rupees (₹)
  final DateTime createdAt;
  final StoreInfo? storeInfo; // Snapshot of store details at time of billing

  Bill copyWith({
    int? id,
    String? billNumber,
    String? patientName,
    String? doctorName,
    DateTime? date,
    List<BillItem>? items,
    int? totalAmount,
    DateTime? createdAt,
    StoreInfo? storeInfo,
  }) {
    return Bill(
      id: id ?? this.id,
      billNumber: billNumber ?? this.billNumber,
      patientName: patientName ?? this.patientName,
      doctorName: doctorName ?? this.doctorName,
      date: date ?? this.date,
      items: items ?? this.items,
      totalAmount: totalAmount ?? this.totalAmount,
      createdAt: createdAt ?? this.createdAt,
      storeInfo: storeInfo ?? this.storeInfo,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'bill_number': billNumber,
      'patient_name': patientName,
      'doctor_name': doctorName,
      'date': _dateToYmd(date),
      'items': jsonEncode(items.map((e) => e.toJson()).toList()),
      'total_amount': totalAmount,
      'created_at': createdAt.toIso8601String(),
      'store_info': storeInfo == null ? null : jsonEncode(storeInfo!.toMap()),
    };
  }

  factory Bill.fromMap(Map<String, dynamic> map) {
    final rawItems = (map['items'] as String? ?? '[]').trim();
    final decoded = jsonDecode(rawItems);
    final itemList = decoded is List
        ? decoded
              .map((e) => BillItem.fromJson((e as Map).cast<String, dynamic>()))
              .toList()
        : <BillItem>[];

    // Fallback support for older schema with 'total_paise'
    int resolvedTotal = (map['total_amount'] as num?)?.toInt() ?? 0;
    if (resolvedTotal == 0 && map['total_paise'] != null) {
      resolvedTotal = ((map['total_paise'] as num?)?.toInt() ?? 0) ~/ 100;
    }

    StoreInfo? resolvedStoreInfo;
    final rawStore = map['store_info'] as String?;
    if (rawStore != null && rawStore.trim().isNotEmpty) {
      try {
        final decodedStore = jsonDecode(rawStore);
        if (decodedStore is Map<String, dynamic>) {
          resolvedStoreInfo = StoreInfo.fromMap(decodedStore);
        } else if (decodedStore is Map) {
          resolvedStoreInfo =
              StoreInfo.fromMap(decodedStore.cast<String, dynamic>());
        }
      } catch (_) {}
    }
    // Past bills default to the original state pharmacy info
    resolvedStoreInfo ??= const StoreInfo();

    return Bill(
      id: (map['id'] as num?)?.toInt(),
      billNumber: (map['bill_number'] as String? ?? '').trim(),
      patientName: (map['patient_name'] as String? ?? '').trim(),
      doctorName: (map['doctor_name'] as String? ?? '').trim(),
      date:
          DateTime.tryParse((map['date'] as String? ?? '').trim()) ??
          DateTime.now(),
      items: itemList,
      totalAmount: resolvedTotal,
      createdAt:
          DateTime.tryParse((map['created_at'] as String? ?? '').trim()) ??
          DateTime.now(),
      storeInfo: resolvedStoreInfo,
    );
  }

  static String _dateToYmd(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }
}
