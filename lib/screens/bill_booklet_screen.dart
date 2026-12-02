import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../db/database_helper.dart';
import '../models/bill.dart';
import '../utils/pdf_generator.dart';
import 'bill_preview_screen.dart';

enum DateFilterOption {
  today,
  thisWeek,
  thisMonth,
  thisYear,
  yesterday,
  lastWeek,
  lastMonth,
  lastYear,
  custom,
  all,
}

class BillBookletScreen extends StatefulWidget {
  const BillBookletScreen({super.key});

  @override
  State<BillBookletScreen> createState() => _BillBookletScreenState();
}

class _BillBookletScreenState extends State<BillBookletScreen> {
  final TextEditingController _searchController = TextEditingController();

  DateTime? _fromDate;
  DateTime? _toDate;
  String _filterName = 'All';

  List<Bill> _bills = [];
  bool _loading = true;
  bool _printing = false;

  // Multi-selection for bulk deletion
  bool _isSelectionMode = false;
  final Set<int> _selectedBillIds = {};

  @override
  void initState() {
    super.initState();
    _loadBills(showSpinner: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadBills({bool showSpinner = false}) async {
    if (showSpinner) setState(() => _loading = true);
    final bills = await DatabaseHelper.instance.getAllBills(
      search: _searchController.text.trim(),
      fromDate: _fromDate,
      toDate: _toDate,
    );
    if (!mounted) return;
    setState(() {
      _bills = bills;
      // Retain only selected IDs that still exist
      final existingIds = bills.map((b) => b.id).whereType<int>().toSet();
      _selectedBillIds.removeWhere((id) => !existingIds.contains(id));
      if (_selectedBillIds.isEmpty) {
        _isSelectionMode = false;
      }
      _loading = false;
    });
  }

  int get _totalRevenue =>
      _bills.fold<int>(0, (sum, bill) => sum + bill.totalAmount);

  void _applyDateFilter(DateFilterOption option) async {
    final now = DateTime.now();

    switch (option) {
      case DateFilterOption.today:
        setState(() {
          _fromDate = DateTime(now.year, now.month, now.day);
          _toDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
          _filterName = 'Today';
        });
        _loadBills();
        break;

      case DateFilterOption.yesterday:
        final yesterday = now.subtract(const Duration(days: 1));
        setState(() {
          _fromDate = DateTime(yesterday.year, yesterday.month, yesterday.day);
          _toDate = DateTime(yesterday.year, yesterday.month, yesterday.day, 23, 59, 59);
          _filterName = 'Yesterday';
        });
        _loadBills();
        break;

      case DateFilterOption.thisWeek:
        final start = DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: now.weekday - 1));
        final end = start.add(
          const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
        );
        setState(() {
          _fromDate = start;
          _toDate = end;
          _filterName = 'This Week';
        });
        _loadBills();
        break;

      case DateFilterOption.lastWeek:
        final start = DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: now.weekday + 6));
        final end = start.add(
          const Duration(days: 6, hours: 23, minutes: 59, seconds: 59),
        );
        setState(() {
          _fromDate = start;
          _toDate = end;
          _filterName = 'Last Week';
        });
        _loadBills();
        break;

      case DateFilterOption.thisMonth:
        setState(() {
          _fromDate = DateTime(now.year, now.month, 1);
          _toDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
          _filterName = 'This Month';
        });
        _loadBills();
        break;

      case DateFilterOption.lastMonth:
        setState(() {
          _fromDate = DateTime(now.year, now.month - 1, 1);
          _toDate = DateTime(now.year, now.month, 0, 23, 59, 59);
          _filterName = 'Last Month';
        });
        _loadBills();
        break;

      case DateFilterOption.thisYear:
        // Indian Financial Year: April 1 to March 31
        final fyStartYear = now.month >= 4 ? now.year : now.year - 1;
        setState(() {
          _fromDate = DateTime(fyStartYear, 4, 1);
          _toDate = DateTime(fyStartYear + 1, 3, 31, 23, 59, 59);
          _filterName = 'FY $fyStartYear-${(fyStartYear + 1) % 100}';
        });
        _loadBills();
        break;

      case DateFilterOption.lastYear:
        // Last Indian Financial Year: April 1 to March 31
        final fyStartYear = (now.month >= 4 ? now.year : now.year - 1) - 1;
        setState(() {
          _fromDate = DateTime(fyStartYear, 4, 1);
          _toDate = DateTime(fyStartYear + 1, 3, 31, 23, 59, 59);
          _filterName = 'FY $fyStartYear-${(fyStartYear + 1) % 100}';
        });
        _loadBills();
        break;

      case DateFilterOption.custom:
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2020),
          lastDate: DateTime(2100),
          initialDateRange: _fromDate != null && _toDate != null
              ? DateTimeRange(start: _fromDate!, end: _toDate!)
              : DateTimeRange(
                  start: now.subtract(const Duration(days: 30)),
                  end: now,
                ),
        );
        if (picked != null) {
          final df = DateFormat('dd/MM/yy');
          setState(() {
            _fromDate = picked.start;
            _toDate = picked.end;
            _filterName = '${df.format(picked.start)} - ${df.format(picked.end)}';
          });
          _loadBills();
        }
        break;

      case DateFilterOption.all:
        _clearDateFilter();
        break;
    }
  }

  void _clearDateFilter() {
    setState(() {
      _fromDate = null;
      _toDate = null;
      _filterName = 'All';
    });
    _loadBills();
  }

  String _dateLabel() {
    if (_fromDate != null && _toDate != null) {
      final df = DateFormat('dd/MM/yyyy');
      return '${df.format(_fromDate!)} - ${df.format(_toDate!)}';
    }
    return 'State Pharmacy Booklet';
  }

  Future<void> _printBooklet() async {
    if (_bills.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No bills to print in this booklet.')),
      );
      return;
    }

    setState(() => _printing = true);
    try {
      final storeInfo = await DatabaseHelper.instance.getStoreInfo();
      await Printing.layoutPdf(
        onLayout: (format) async {
          final bytes = await PdfGenerator.buildSixBillsA4PdfBytes(
            bills: _bills,
            dateLabel: _dateLabel(),
            storeInfo: storeInfo,
            pageFormat: format,
          );
          return Uint8List.fromList(bytes);
        },
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _shareBookletPdf() async {
    if (_bills.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No bills to export.')),
      );
      return;
    }

    setState(() => _printing = true);
    try {
      final storeInfo = await DatabaseHelper.instance.getStoreInfo();
      final file = await PdfGenerator.generateSixBillsA4Pdf(
        bills: _bills,
        dateLabel: _dateLabel(),
        storeInfo: storeInfo,
      );
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Bills Booklet (${_dateLabel()})',
      );
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  // --- Multi-Selection / Bulk Deletion ---
  void _toggleBillSelection(int id) {
    setState(() {
      if (_selectedBillIds.contains(id)) {
        _selectedBillIds.remove(id);
        if (_selectedBillIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedBillIds.add(id);
      }
    });
  }

  void _toggleSelectAll() {
    setState(() {
      if (_selectedBillIds.length == _bills.length) {
        _selectedBillIds.clear();
        _isSelectionMode = false;
      } else {
        _selectedBillIds.clear();
        for (final b in _bills) {
          if (b.id != null) _selectedBillIds.add(b.id!);
        }
      }
    });
  }

  void _cancelSelection() {
    setState(() {
      _selectedBillIds.clear();
      _isSelectionMode = false;
    });
  }

  Future<void> _deleteSelectedBills() async {
    if (_selectedBillIds.isEmpty) return;

    final count = _selectedBillIds.length;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Bills'),
        content: Text('Permanently delete $count selected bill${count == 1 ? '' : 's'}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await DatabaseHelper.instance.deleteBills(_selectedBillIds.toList());
      setState(() {
        _selectedBillIds.clear();
        _isSelectionMode = false;
      });
      await _loadBills();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted $count bill${count == 1 ? '' : 's'}.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFilterActive = _fromDate != null && _toDate != null;

    return Scaffold(
      appBar: _isSelectionMode
          ? AppBar(
              backgroundColor: const Color(0xFF1A237E),
              leading: IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Cancel',
                onPressed: _cancelSelection,
              ),
              title: Text('${_selectedBillIds.length} Selected'),
              actions: [
                IconButton(
                  icon: Icon(
                    _selectedBillIds.length == _bills.length && _bills.isNotEmpty
                        ? Icons.deselect
                        : Icons.select_all,
                  ),
                  tooltip: _selectedBillIds.length == _bills.length
                      ? 'Deselect All'
                      : 'Select All',
                  onPressed: _toggleSelectAll,
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete Selected',
                  onPressed: _selectedBillIds.isEmpty ? null : _deleteSelectedBills,
                ),
              ],
            )
          : AppBar(
              title: const Text('Bill Booklet'),
              actions: [
                // Print A4 (6/Page) icon button
                IconButton(
                  tooltip: 'Print A4 (6 Bills/Page)',
                  icon: const Icon(Icons.print),
                  onPressed: _printing ? null : _printBooklet,
                ),
                // Share PDF icon button
                IconButton(
                  tooltip: 'Share Booklet PDF',
                  icon: const Icon(Icons.share),
                  onPressed: _printing ? null : _shareBookletPdf,
                ),
                // Filter dropdown button
                PopupMenuButton<DateFilterOption>(
                  tooltip: 'Filter Bills',
                  icon: Icon(
                    dateFilterActive
                        ? Icons.filter_alt
                        : Icons.filter_alt_outlined,
                  ),
                  onSelected: _applyDateFilter,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: DateFilterOption.today,
                      child: Text('Today'),
                    ),
                    PopupMenuItem(
                      value: DateFilterOption.yesterday,
                      child: Text('Yesterday'),
                    ),
                    PopupMenuItem(
                      value: DateFilterOption.thisWeek,
                      child: Text('This Week'),
                    ),
                    PopupMenuItem(
                      value: DateFilterOption.lastWeek,
                      child: Text('Last Week'),
                    ),
                    PopupMenuItem(
                      value: DateFilterOption.thisMonth,
                      child: Text('This Month'),
                    ),
                    PopupMenuItem(
                      value: DateFilterOption.lastMonth,
                      child: Text('Last Month'),
                    ),
                    PopupMenuItem(
                      value: DateFilterOption.thisYear,
                      child: Text('This Year (FY)'),
                    ),
                    PopupMenuItem(
                      value: DateFilterOption.lastYear,
                      child: Text('Last Year (FY)'),
                    ),
                    PopupMenuDivider(),
                    PopupMenuItem(
                      value: DateFilterOption.custom,
                      child: Text('Custom Date Range...'),
                    ),
                    PopupMenuItem(
                      value: DateFilterOption.all,
                      child: Text('Show All Bills'),
                    ),
                  ],
                ),
              ],
            ),
      body: Column(
        children: [
          // Search & Date Filter bar
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by patient name or bill no...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _loadBills();
                        },
                      )
                    : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => _loadBills(),
            ),
          ),

          // Active filter chip + Summary bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Row(
              children: [
                if (dateFilterActive)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Chip(
                      avatar: const Icon(Icons.calendar_today, size: 16),
                      label: Text(_filterName),
                      onDeleted: _clearDateFilter,
                    ),
                  ),
                const Spacer(),
                Text(
                  '${_bills.length} Bill${_bills.length == 1 ? '' : 's'}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Total: ₹$_totalRevenue',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1A237E),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Bills List
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _bills.isEmpty
                    ? const Center(child: Text('No bills found.'))
                    : RefreshIndicator(
                        onRefresh: _loadBills,
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 20),
                          itemCount: _bills.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
                          itemBuilder: (context, index) {
                            final bill = _bills[index];
                            final isSelected =
                                _selectedBillIds.contains(bill.id);
                            final medsSummary = bill.items
                                .map((e) => e.name)
                                .where((e) => e.isNotEmpty)
                                .join(', ');

                            return Card(
                              elevation: isSelected ? 3 : 1,
                              color: isSelected
                                  ? const Color(0xFFE8EAF6)
                                  : Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                                side: isSelected
                                    ? const BorderSide(
                                        color: Color(0xFF1A237E),
                                        width: 1.5,
                                      )
                                    : BorderSide(
                                        color: Colors.grey.shade200,
                                      ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                leading: _isSelectionMode
                                    ? Checkbox(
                                        value: isSelected,
                                        onChanged: (_) {
                                          if (bill.id != null) {
                                            _toggleBillSelection(bill.id!);
                                          }
                                        },
                                      )
                                    : null,
                                title: Row(
                                  children: [
                                    Text(
                                      'Bill No: ${bill.billNumber}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      DateFormat('dd/MM/yyyy')
                                          .format(bill.date),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const SizedBox(height: 4),
                                    Text(
                                      bill.patientName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14,
                                      ),
                                    ),
                                    if (medsSummary.isNotEmpty) ...[
                                      const SizedBox(height: 2),
                                      Text(
                                        medsSummary,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: Colors.grey.shade700,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                trailing: Text(
                                  '₹${bill.totalAmount}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Color(0xFF1A237E),
                                  ),
                                ),
                                onTap: () async {
                                  if (_isSelectionMode) {
                                    if (bill.id != null) {
                                      _toggleBillSelection(bill.id!);
                                    }
                                  } else {
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => BillPreviewScreen(
                                          bill: bill,
                                          isDraft: false,
                                        ),
                                      ),
                                    );
                                    _loadBills();
                                  }
                                },
                                onLongPress: () {
                                  if (bill.id != null) {
                                    setState(() {
                                      _isSelectionMode = true;
                                      _toggleBillSelection(bill.id!);
                                    });
                                  }
                                },
                              ),
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
