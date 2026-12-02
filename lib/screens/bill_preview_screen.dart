import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../db/database_helper.dart';
import '../models/bill.dart';
import '../models/store_info.dart';
import '../utils/pdf_generator.dart';
import 'new_bill_screen.dart';

class BillPreviewScreen extends StatefulWidget {
  const BillPreviewScreen({
    super.key,
    required this.bill,
    this.isDraft = false,
  });

  final Bill bill;
  final bool isDraft;

  @override
  State<BillPreviewScreen> createState() => _BillPreviewScreenState();
}

class _BillPreviewScreenState extends State<BillPreviewScreen> {
  static const Color _inkBlue = Color(0xFF445E9A);
  bool _busy = false;
  late Bill _bill;
  StoreInfo _storeInfo = const StoreInfo();

  @override
  void initState() {
    super.initState();
    _bill = widget.bill;
    if (_bill.storeInfo != null) {
      _storeInfo = _bill.storeInfo!;
    } else {
      _loadStoreInfo();
    }
  }

  Future<void> _loadStoreInfo() async {
    final info = await DatabaseHelper.instance.getStoreInfo();
    if (mounted) setState(() => _storeInfo = info);
  }

  List<BillItem> get _filledItems =>
      _bill.items.where((e) => e.name.trim().isNotEmpty).toList();

  Future<void> _sharePdf() async {
    setState(() => _busy = true);
    try {
      final file = await PdfGenerator.generateBillPdf(
        _bill,
        storeInfo: _storeInfo,
      );
      await Share.shareXFiles(
        [XFile(file.path)],
        text: '${_storeInfo.shopName} Bill ${_bill.billNumber}',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _printPdf() async {
    setState(() => _busy = true);
    try {
      await Printing.layoutPdf(
        onLayout: (format) async {
          final bytes = await PdfGenerator.buildBillPdfBytes(
            _bill,
            storeInfo: _storeInfo,
            pageFormat: format,
          );
          return Uint8List.fromList(bytes);
        },
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editBill() async {
    final updated = await Navigator.push<Bill>(
      context,
      MaterialPageRoute(builder: (_) => NewBillScreen(bill: _bill)),
    );
    if (updated != null && mounted) {
      setState(() => _bill = updated);
    }
  }

  Future<void> _deleteBill() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Bill'),
        content: Text('Delete Bill No ${_bill.billNumber}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && _bill.id != null) {
      await DatabaseHelper.instance.deleteBill(_bill.id!);
      if (mounted) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isDraft ? 'Preview Bill' : 'Bill #${_bill.billNumber}'),
        actions: [
          if (!widget.isDraft) ...[
            IconButton(
              tooltip: 'Print Bill Slip',
              icon: const Icon(Icons.print),
              onPressed: _busy ? null : _printPdf,
            ),
            IconButton(
              tooltip: 'Share PDF',
              icon: const Icon(Icons.share),
              onPressed: _busy ? null : _sharePdf,
            ),
            IconButton(
              tooltip: 'Edit Bill',
              icon: const Icon(Icons.edit),
              onPressed: _busy ? null : _editBill,
            ),
            IconButton(
              tooltip: 'Delete Bill',
              icon: const Icon(Icons.delete_outline),
              onPressed: _busy ? null : _deleteBill,
            ),
          ],
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(12),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: _billSlipCard(),
          ),
        ),
      ),
    );
  }

  Widget _billSlipCard() {
    final bill = _bill;
    final rows = _buildRows();

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(8),
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: _inkBlue, width: 1.2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'No. ${bill.billNumber}',
                    style: const TextStyle(
                      color: _inkBlue,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  const Text(
                    'CASH BILL',
                    style: TextStyle(
                      color: _inkBlue,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Ph: ${_storeInfo.phone}',
                    style: const TextStyle(color: _inkBlue, fontSize: 11),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: _inkBlue, width: 1),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                child: Text(
                  _storeInfo.shopName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _inkBlue,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                _storeInfo.address,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _inkBlue, fontSize: 9.5),
              ),
              const SizedBox(height: 6),
              _lineField(
                label: 'Name',
                value: bill.patientName,
                tailLabel: 'Date',
                tailValue: DateFormat('dd/MM/yyyy').format(bill.date),
              ),
              const SizedBox(height: 2),
              _lineField(label: 'Dr.', value: bill.doctorName),
              const SizedBox(height: 5),
              Table(
                border: TableBorder.all(color: _inkBlue, width: 1),
                columnWidths: const {
                  0: FlexColumnWidth(0.55),
                  1: FlexColumnWidth(3.05),
                  2: FlexColumnWidth(1.45),
                  3: FlexColumnWidth(1.05),
                },
                children: [
                  const TableRow(
                    children: [
                      _SlipCell('Qty', header: true, align: TextAlign.center),
                      _SlipCell('Particulars', header: true),
                      _SlipCell('B.N. ED', header: true),
                      _SlipCell('Amount (₹)', header: true, align: TextAlign.right),
                    ],
                  ),
                  ...rows.map(
                    (row) => TableRow(
                      children: [
                        _SlipCell(row.qty, align: TextAlign.center),
                        _SlipCell(row.particulars),
                        row.isTotal
                            ? _SlipCell(
                                row.batchEd,
                                bold: true,
                                align: TextAlign.left,
                              )
                            : _BatchEdSlipCell(row.batchEd),
                        _SlipCell(
                          row.amount,
                          bold: row.isTotal,
                          align: TextAlign.right,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _storeInfo.dlNo,
                style: const TextStyle(color: _inkBlue, fontSize: 11),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 120,
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: _inkBlue, width: 0.9),
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Pharmacist Sign',
                        style: TextStyle(color: _inkBlue, fontSize: 9.5),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lineField({
    required String label,
    required String value,
    String? tailLabel,
    String? tailValue,
  }) {
    return Row(
      children: [
        Text('$label: ', style: const TextStyle(color: _inkBlue, fontSize: 11)),
        Expanded(
          child: Container(
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _inkBlue, width: 0.9)),
            ),
            child: Text(
              value,
              style: const TextStyle(color: _inkBlue, fontSize: 11),
            ),
          ),
        ),
        if (tailLabel != null) ...[
          const SizedBox(width: 8),
          Text(
            '$tailLabel: ',
            style: const TextStyle(color: _inkBlue, fontSize: 11),
          ),
          Container(
            width: 80,
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: _inkBlue, width: 0.9)),
            ),
            child: Text(
              tailValue ?? '',
              style: const TextStyle(color: _inkBlue, fontSize: 11),
            ),
          ),
        ],
      ],
    );
  }

  List<_PreviewRow> _buildRows() {
    final rows = _filledItems
        .map(
          (item) => _PreviewRow(
            qty: item.qty <= 0 ? '' : item.qty.toString(),
            particulars: item.name,
            batchEd: item.displayBatchEd,
            amount: item.amount <= 0 ? '' : '₹${item.amount}',
          ),
        )
        .toList();

    while (rows.length < 7) {
      rows.add(const _PreviewRow());
    }
    rows.add(
      _PreviewRow(
        batchEd: 'TOTAL',
        amount: '₹${_bill.totalAmount}',
        isTotal: true,
      ),
    );
    return rows;
  }
}

class _BatchEdSlipCell extends StatelessWidget {
  const _BatchEdSlipCell(this.value);

  final String value;

  @override
  Widget build(BuildContext context) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return Container(
        constraints: const BoxConstraints(minHeight: 25),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      );
    }

    final lines = trimmed
        .split('\n')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final batchLine = lines.isNotEmpty ? lines[0] : '';
    final edLine = lines.length > 1 ? lines.sublist(1).join(' ') : '';

    return Container(
      constraints: const BoxConstraints(minHeight: 25),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (batchLine.isNotEmpty)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                batchLine,
                maxLines: 1,
                style: const TextStyle(
                  color: Color(0xFF445E9A),
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                ),
              ),
            ),
          if (edLine.isNotEmpty)
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                edLine,
                maxLines: 1,
                style: const TextStyle(
                  color: Color(0xFF445E9A),
                  fontSize: 9.2,
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SlipCell extends StatelessWidget {
  const _SlipCell(
    this.value, {
    this.header = false,
    this.bold = false,
    this.align = TextAlign.left,
  });

  final String value;
  final bool header;
  final bool bold;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    final effectiveFontSize = !header && value.length > 20
        ? (value.length > 28 ? 8.0 : 8.8)
        : (header ? 9.5 : 10.0);

    return Container(
      constraints: const BoxConstraints(minHeight: 25),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      alignment: _toAlignment(align),
      child: Text(
        value,
        textAlign: align,
        softWrap: true,
        style: TextStyle(
          color: const Color(0xFF445E9A),
          fontSize: effectiveFontSize,
          fontWeight: (header || bold) ? FontWeight.w700 : FontWeight.w500,
          height: 1.15,
        ),
      ),
    );
  }

  Alignment _toAlignment(TextAlign value) {
    if (value == TextAlign.right) return Alignment.centerRight;
    if (value == TextAlign.center) return Alignment.center;
    return Alignment.centerLeft;
  }
}

class _PreviewRow {
  const _PreviewRow({
    this.qty = '',
    this.particulars = '',
    this.batchEd = '',
    this.amount = '',
    this.isTotal = false,
  });

  final String qty;
  final String particulars;
  final String batchEd;
  final String amount;
  final bool isTotal;
}
