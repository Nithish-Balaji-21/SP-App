import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/bill.dart';
import '../models/store_info.dart';

class PdfGenerator {
  static final DateFormat _displayDate = DateFormat('dd/MM/yyyy');
  static final PdfColor _inkBlue = PdfColor.fromInt(0xFF445E9A);

  static Future<List<int>> buildBillPdfBytes(
    Bill bill, {
    StoreInfo? storeInfo,
    PdfPageFormat? pageFormat,
  }) async {
    final info = bill.storeInfo ?? storeInfo ?? const StoreInfo();
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: pageFormat ?? PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(10),
        build: (context) {
          return _slipTemplate(bill, compact: false, storeInfo: info);
        },
      ),
    );

    return doc.save();
  }

  static Future<File> generateBillPdf(
    Bill bill, {
    StoreInfo? storeInfo,
  }) async {
    final bytes = await buildBillPdfBytes(bill, storeInfo: storeInfo);
    final dir = await _getPreferredStorageDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final file = File('${dir.path}/bill_${bill.billNumber}_$stamp.pdf');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static List<Bill> orderedForBooklet(List<Bill> bills) {
    final sorted = List<Bill>.from(bills);
    sorted.sort((a, b) {
      final numA = int.tryParse(a.billNumber.trim());
      final numB = int.tryParse(b.billNumber.trim());
      if (numA != null && numB != null && numA != numB) {
        return numA.compareTo(numB);
      }
      final dateCmp = a.createdAt.compareTo(b.createdAt);
      if (dateCmp != 0) return dateCmp;
      return (a.id ?? 0).compareTo(b.id ?? 0);
    });
    return sorted;
  }

  static Future<List<int>> buildSixBillsA4PdfBytes({
    required List<Bill> bills,
    required String dateLabel,
    StoreInfo? storeInfo,
    PdfPageFormat? pageFormat,
  }) async {
    final info = storeInfo ?? const StoreInfo();
    final doc = pw.Document();
    final orderedBills = orderedForBooklet(bills);
    final pages = <List<Bill>>[];
    const slipsPerPage = 6;

    for (var i = 0; i < orderedBills.length; i += slipsPerPage) {
      final end = (i + slipsPerPage < orderedBills.length)
          ? i + slipsPerPage
          : orderedBills.length;
      pages.add(orderedBills.sublist(i, end));
    }
    if (pages.isEmpty) {
      pages.add(<Bill>[]);
    }

    for (final pageBills in pages) {
      doc.addPage(
        pw.Page(
          pageFormat: pageFormat ?? PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(8),
          build: (context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                pw.Text(
                  dateLabel,
                  style: const pw.TextStyle(fontSize: 8.5),
                  textAlign: pw.TextAlign.right,
                ),
                pw.SizedBox(height: 3),
                pw.Expanded(
                  child: pw.Column(
                    children: List.generate(3, (row) {
                      return pw.Expanded(
                        child: pw.Row(
                          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                          children: List.generate(2, (col) {
                            final index = (col * 3) + row;
                            final bill = index < pageBills.length
                                ? pageBills[index]
                                : null;
                            return pw.Expanded(
                              child: pw.Padding(
                                padding: const pw.EdgeInsets.all(3),
                                child: _slipTemplate(
                                  bill,
                                  compact: true,
                                  storeInfo: bill?.storeInfo ?? info,
                                ),
                              ),
                            );
                          }),
                        ),
                      );
                    }),
                  ),
                ),
              ],
            );
          },
        ),
      );
    }
    return doc.save();
  }

  static Future<File> generateSixBillsA4Pdf({
    required List<Bill> bills,
    required String dateLabel,
    StoreInfo? storeInfo,
  }) async {
    final bytes = await buildSixBillsA4PdfBytes(
      bills: bills,
      dateLabel: dateLabel,
      storeInfo: storeInfo,
    );
    final dir = await _getPreferredStorageDirectory();
    final stamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final file = File('${dir.path}/bills_booklet_$stamp.pdf');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static pw.Widget _slipTemplate(
    Bill? bill, {
    required bool compact,
    required StoreInfo storeInfo,
  }) {
    final titleSize = compact ? 11.0 : 16.0;
    final textSize = compact ? 6.8 : 8.8;
    final headSize = compact ? 6.5 : 8.0;
    final rowHeight = compact ? 17.5 : 21.0;
    final details = bill;
    final itemRows = _toRows(details);

    return pw.Container(
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _inkBlue, width: 1),
      ),
      padding: pw.EdgeInsets.all(compact ? 4 : 6),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: [
          pw.Row(
            children: [
              pw.Text(
                details == null ? 'No.' : 'No. ${details.billNumber}',
                style: pw.TextStyle(
                  fontSize: textSize,
                  color: _inkBlue,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Spacer(),
              pw.Text(
                'CASH BILL',
                style: pw.TextStyle(
                  fontSize: headSize,
                  color: _inkBlue,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Spacer(),
              pw.Text(
                'Ph: ${storeInfo.phone}',
                style: pw.TextStyle(fontSize: textSize, color: _inkBlue),
              ),
            ],
          ),
          pw.SizedBox(height: compact ? 2 : 3),
          pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _inkBlue, width: 0.8),
            ),
            padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            child: pw.Text(
              storeInfo.shopName,
              style: pw.TextStyle(
                color: _inkBlue,
                fontWeight: pw.FontWeight.bold,
                fontSize: titleSize,
              ),
              textAlign: pw.TextAlign.center,
            ),
          ),
          pw.SizedBox(height: compact ? 1.5 : 2),
          pw.Text(
            storeInfo.address,
            style: pw.TextStyle(fontSize: textSize - 0.2, color: _inkBlue),
            textAlign: pw.TextAlign.center,
          ),
          pw.SizedBox(height: compact ? 2 : 4),
          _lineLabel(
            'Name',
            details?.patientName ?? '',
            tailLabel: 'Date',
            tailValue: details == null ? '' : _displayDate.format(details.date),
            fontSize: textSize,
          ),
          pw.SizedBox(height: 2),
          _lineLabel('Dr.', details?.doctorName ?? '', fontSize: textSize),
          pw.SizedBox(height: compact ? 2 : 3),
          _itemsGrid(
            itemRows,
            rowHeight: rowHeight,
            fontSize: textSize,
            headSize: headSize,
          ),
          pw.SizedBox(height: compact ? 4 : 6),
          pw.Text(
            storeInfo.dlNo,
            style: pw.TextStyle(fontSize: textSize, color: _inkBlue),
          ),
          pw.SizedBox(height: compact ? 22 : 26),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                children: [
                  pw.Container(
                    width: compact ? 80 : 115,
                    decoration: pw.BoxDecoration(
                      border: pw.Border(
                        bottom: pw.BorderSide(color: _inkBlue, width: 0.7),
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 1.5),
                  pw.Text(
                    'Pharmacist Sign',
                    style: pw.TextStyle(
                      fontSize: compact ? 5.8 : 7.5,
                      color: _inkBlue,
                    ),
                  ),
                ],
              ),
            ],
          ),
          pw.Spacer(),
        ],
      ),
    );
  }

  static pw.Widget _itemsGrid(
    List<Map<String, String>> rows, {
    required double rowHeight,
    required double fontSize,
    required double headSize,
  }) {
    return pw.Table(
      border: pw.TableBorder.all(color: _inkBlue, width: 0.8),
      columnWidths: const {
        0: pw.FlexColumnWidth(0.55),
        1: pw.FlexColumnWidth(3.05),
        2: pw.FlexColumnWidth(1.45),
        3: pw.FlexColumnWidth(1.05),
      },
      children: [
        pw.TableRow(
          children: [
            _headCell('Qty', headSize),
            _headCell('Particulars', headSize),
            _headCell('B.N. ED', headSize),
            _headCell('Amount', headSize),
          ],
        ),
        ...rows.map(
          (row) {
            final isTotal = row['isTotal'] == 'true';
            return pw.TableRow(
              children: [
                _bodyCell(row['qty']!, fontSize, rowHeight, pw.TextAlign.center),
                _bodyCell(
                  row['particulars']!,
                  fontSize,
                  rowHeight,
                  pw.TextAlign.left,
                ),
                isTotal
                    ? _bodyCell(
                        row['bned']!,
                        fontSize,
                        rowHeight,
                        pw.TextAlign.left,
                        bold: true,
                      )
                    : _batchEdCell(row['bned']!, fontSize, rowHeight),
                _bodyCell(
                  row['amount']!,
                  fontSize,
                  rowHeight,
                  pw.TextAlign.right,
                  bold: isTotal,
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  static pw.Widget _lineLabel(
    String label,
    String value, {
    required double fontSize,
    String? tailLabel,
    String? tailValue,
  }) {
    return pw.Row(
      children: [
        pw.Text(
          '$label: ',
          style: pw.TextStyle(fontSize: fontSize, color: _inkBlue),
        ),
        pw.Expanded(
          child: pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _inkBlue, width: 0.7),
              ),
            ),
            padding: const pw.EdgeInsets.only(bottom: 1),
            child: pw.Text(
              value,
              style: pw.TextStyle(fontSize: fontSize, color: _inkBlue),
            ),
          ),
        ),
        if (tailLabel != null) ...[
          pw.SizedBox(width: 8),
          pw.Text(
            '$tailLabel: ',
            style: pw.TextStyle(fontSize: fontSize, color: _inkBlue),
          ),
          pw.Container(
            width: 64,
            decoration: pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: _inkBlue, width: 0.7),
              ),
            ),
            padding: const pw.EdgeInsets.only(bottom: 1),
            child: pw.Text(
              tailValue ?? '',
              style: pw.TextStyle(fontSize: fontSize, color: _inkBlue),
            ),
          ),
        ],
      ],
    );
  }

  static pw.Widget _headCell(String text, double size) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      alignment: pw.Alignment.center,
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: size,
          fontWeight: pw.FontWeight.bold,
          color: _inkBlue,
        ),
      ),
    );
  }

  static pw.Widget _batchEdCell(
    String text,
    double size,
    double minHeight,
  ) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      return pw.Container(
        constraints: pw.BoxConstraints(minHeight: minHeight),
        padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      );
    }

    final lines = trimmed
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final batchLine = lines.isNotEmpty ? lines[0] : '';
    final edLine = lines.length > 1 ? lines.sublist(1).join(' ') : '';

    return pw.Container(
      constraints: pw.BoxConstraints(minHeight: minHeight),
      padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      alignment: pw.Alignment.centerLeft,
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.center,
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          if (batchLine.isNotEmpty)
            pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              alignment: pw.Alignment.centerLeft,
              child: pw.Text(
                batchLine,
                maxLines: 1,
                style: pw.TextStyle(fontSize: size, color: _inkBlue),
              ),
            ),
          if (edLine.isNotEmpty)
            pw.FittedBox(
              fit: pw.BoxFit.scaleDown,
              alignment: pw.Alignment.centerLeft,
              child: pw.Text(
                edLine,
                maxLines: 1,
                style: pw.TextStyle(fontSize: size * 0.92, color: _inkBlue),
              ),
            ),
        ],
      ),
    );
  }

  static pw.Widget _bodyCell(
    String text,
    double size,
    double minHeight,
    pw.TextAlign align, {
    bool bold = false,
  }) {
    final effectiveSize = text.length > 20
        ? (text.length > 28 ? size * 0.8 : size * 0.88)
        : size;

    return pw.Container(
      constraints: pw.BoxConstraints(minHeight: minHeight),
      padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      alignment: _textAlignToAlignment(align),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: effectiveSize,
          color: _inkBlue,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          lineSpacing: 1.1,
        ),
        textAlign: align,
      ),
    );
  }

  static List<Map<String, String>> _toRows(Bill? bill) {
    final rows = <Map<String, String>>[];
    if (bill != null) {
      for (final item in bill.items) {
        rows.add({
          'qty': item.qty <= 0 ? '' : item.qty.toString(),
          'particulars': item.name,
          'bned': item.displayBatchEd,
          'amount': item.amount <= 0 ? '' : item.amount.toString(),
        });
      }
    }

    const minMedicineRows = 7;
    while (rows.length < minMedicineRows) {
      rows.add({'qty': '', 'particulars': '', 'bned': '', 'amount': ''});
    }
    rows.add({
      'qty': '',
      'particulars': '',
      'bned': 'TOTAL',
      'amount': bill == null ? '' : 'Rs. ${bill.totalAmount}',
      'isTotal': 'true',
    });
    return rows;
  }

  static pw.Alignment _textAlignToAlignment(pw.TextAlign align) {
    switch (align) {
      case pw.TextAlign.right:
        return pw.Alignment.centerRight;
      case pw.TextAlign.center:
        return pw.Alignment.center;
      default:
        return pw.Alignment.centerLeft;
    }
  }

  static Future<Directory> _getPreferredStorageDirectory() async {
    if (Platform.isAndroid) {
      final downloads = await getExternalStorageDirectories(
        type: StorageDirectory.downloads,
      );
      if (downloads != null && downloads.isNotEmpty) {
        return downloads.first;
      }
    }
    return getApplicationDocumentsDirectory();
  }
}
