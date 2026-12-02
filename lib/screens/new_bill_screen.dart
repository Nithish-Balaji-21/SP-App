import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../db/database_helper.dart';
import '../models/bill.dart';
import '../models/store_info.dart';
import '../widgets/autocomplete_text_field.dart';
import '../widgets/medicine_row_widget.dart';
import 'bill_preview_screen.dart';

class NewBillScreen extends StatefulWidget {
  const NewBillScreen({
    super.key,
    this.bill,
    this.isDuplicate = false,
  });

  final Bill? bill;
  final bool isDuplicate;

  @override
  State<NewBillScreen> createState() => _NewBillScreenState();
}

class _NewBillScreenState extends State<NewBillScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _billNoController;
  final TextEditingController _patientController = TextEditingController();
  final TextEditingController _doctorController = TextEditingController();

  DateTime _selectedDate = DateTime.now();
  bool _saving = false;
  bool _loading = true;

  final List<BillItem> _items = [
    BillItem(qty: 1, name: '', batchEd: '', amount: 0),
  ];
  final List<int> _rowIds = [0];
  int _nextRowId = 1;

  List<String> _patientOptions = [];
  List<String> _doctorOptions = [];
  List<String> _medicineOptions = [];
  StoreInfo _currentStoreInfo = const StoreInfo();

  bool get _isEditingExisting => widget.bill != null && !widget.isDuplicate;

  @override
  void initState() {
    super.initState();
    _billNoController = TextEditingController();
    final existing = widget.bill;
    if (existing != null) {
      if (widget.isDuplicate) {
        _loadNextBillNo();
        _selectedDate = DateTime.now();
      } else {
        _billNoController.text = existing.billNumber;
        _selectedDate = existing.date;
      }
      _patientController.text = existing.patientName;
      _doctorController.text = existing.doctorName;
      _setItems(existing.items);
    } else {
      _loadNextBillNo();
    }
    _loadMasterData();
  }

  void _setItems(List<BillItem> source) {
    _items
      ..clear()
      ..addAll(
        source.isEmpty
            ? [BillItem(qty: 1, name: '', batchEd: '', amount: 0)]
            : source.map((e) => e.copyWith()).toList(),
      );
    _rowIds
      ..clear()
      ..addAll(List<int>.generate(_items.length, (index) => _nextRowId++));
  }

  @override
  void dispose() {
    _billNoController.dispose();
    _patientController.dispose();
    _doctorController.dispose();
    super.dispose();
  }

  Future<void> _loadNextBillNo() async {
    final next = await DatabaseHelper.instance.getNextBillNumber();
    if (!mounted) return;
    _billNoController.text = next.toString();
  }

  void _resetForNextBill() {
    _patientController.clear();
    setState(() {
      _selectedDate = DateTime.now();
      _items
        ..clear()
        ..add(BillItem(qty: 1, name: '', batchEd: '', amount: 0));
      _rowIds
        ..clear()
        ..add(_nextRowId++);
    });
    _loadNextBillNo();
  }

  Future<void> _loadMasterData() async {
    final patients = await DatabaseHelper.instance.getPatients();
    final doctors = await DatabaseHelper.instance.getDoctors();
    final medicines = await DatabaseHelper.instance.getMedicines();
    final storeInfo = await DatabaseHelper.instance.getStoreInfo();
    if (!mounted) return;
    setState(() {
      _patientOptions = patients;
      _doctorOptions = doctors;
      _medicineOptions = medicines;
      _currentStoreInfo = storeInfo;
      _loading = false;
    });
  }

  int get _totalAmount {
    return _items.fold<int>(0, (sum, item) => sum + item.amount);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  void _addMedicine() {
    setState(() {
      _items.add(BillItem(qty: 1, name: '', batchEd: '', amount: 0));
      _rowIds.add(_nextRowId++);
    });
  }

  void _deleteMedicineAt(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _items.removeAt(index);
      _rowIds.removeAt(index);
      if (_items.isEmpty) {
        _items.add(BillItem(qty: 1, name: '', batchEd: '', amount: 0));
        _rowIds.add(_nextRowId++);
      }
    });
  }

  Bill _buildCurrentBill() {
    final cleanedItems = _items
        .where((item) => item.name.trim().isNotEmpty)
        .map(
          (item) => item.copyWith(
            name: item.name.trim(),
            batchEd: item.batchEd.trim(),
          ),
        )
        .toList();

    return Bill(
      id: _isEditingExisting ? widget.bill?.id : null,
      billNumber: _billNoController.text.trim(),
      patientName: _patientController.text.trim(),
      doctorName: _doctorController.text.trim(),
      date: _selectedDate,
      items: cleanedItems,
      totalAmount: _totalAmount,
      createdAt: _isEditingExisting
          ? (widget.bill?.createdAt ?? DateTime.now())
          : DateTime.now(),
      storeInfo: _isEditingExisting
          ? (widget.bill?.storeInfo ?? _currentStoreInfo)
          : _currentStoreInfo,
    );
  }

  Future<void> _previewBill() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final bill = _buildCurrentBill();
    if (bill.items.isEmpty) {
      _showSnack('Add at least one medicine item.');
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BillPreviewScreen(bill: bill, isDraft: true),
      ),
    );
  }

  Future<void> _saveBill() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final bill = _buildCurrentBill();
    if (bill.items.isEmpty) {
      _showSnack('Add at least one medicine item.');
      return;
    }

    if (bill.billNumber.isEmpty) {
      _showSnack('Enter bill number.');
      return;
    }

    setState(() => _saving = true);

    // Show loading spinner dialog
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(
          child: Card(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 18),
                  Text(
                    'Saving bill...',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    try {
      Bill stored;
      if (_isEditingExisting) {
        await DatabaseHelper.instance.updateBill(bill);
        stored = (await DatabaseHelper.instance.getBillById(bill.id!)) ?? bill;
      } else {
        final id = await DatabaseHelper.instance.insertBill(bill);
        stored = (await DatabaseHelper.instance.getBillById(id)) ?? bill;
      }

      if (!mounted) return;

      // Dismiss loading dialog
      Navigator.of(context, rootNavigator: true).pop();

      _showSnack('Bill #${stored.billNumber} saved! Total: ₹${stored.totalAmount}');

      if (_isEditingExisting) {
        await Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => BillPreviewScreen(bill: stored, isDraft: false),
          ),
        );
      } else {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => BillPreviewScreen(bill: stored, isDraft: false),
          ),
        );
        if (mounted) {
          _resetForNextBill();
        }
      }
    } catch (e) {
      if (mounted) {
        // Dismiss loading dialog on error
        Navigator.of(context, rootNavigator: true).pop();
        _showSnack('Failed to save bill: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditingExisting ? 'Edit Bill' : 'New Bill'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _billNoController,
                          keyboardType: TextInputType.text,
                          decoration: const InputDecoration(
                            labelText: 'Bill Number',
                            border: OutlineInputBorder(),
                          ),
                          validator: (val) => (val ?? '').trim().isEmpty
                              ? 'Enter bill no'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 3,
                        child: InkWell(
                          onTap: _pickDate,
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Date',
                              border: OutlineInputBorder(),
                            ),
                            child: Text(
                              DateFormat('dd/MM/yyyy').format(_selectedDate),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AutocompleteTextField(
                    controller: _patientController,
                    labelText: 'Patient Name',
                    hintText: 'Type or choose customer name',
                    optionsBuilder: (textEditingValue) {
                      final q = textEditingValue.text.trim().toLowerCase();
                      if (q.isEmpty) return _patientOptions.take(20);
                      return _patientOptions
                          .where((p) => p.toLowerCase().contains(q))
                          .take(20);
                    },
                    validator: (val) => (val ?? '').trim().isEmpty
                        ? 'Enter patient name'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  AutocompleteTextField(
                    controller: _doctorController,
                    labelText: 'Doctor Name (Optional)',
                    hintText: 'Type or choose doctor',
                    optionsBuilder: (textEditingValue) {
                      final q = textEditingValue.text.trim().toLowerCase();
                      if (q.isEmpty) return _doctorOptions.take(20);
                      return _doctorOptions
                          .where((d) => d.toLowerCase().contains(q))
                          .take(20);
                    },
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Medicines',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        '${_items.length} item(s)',
                        style: const TextStyle(color: Colors.grey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ..._items.asMap().entries.map((entry) {
                    final index = entry.key;
                    final item = entry.value;
                    return MedicineRowWidget(
                      key: ValueKey('med_${_rowIds[index]}'),
                      index: index,
                      item: item,
                      medicineOptions: _medicineOptions,
                      onChanged: (updated) {
                        setState(() {
                          _items[index] = updated;
                        });
                      },
                      onDelete: () => _deleteMedicineAt(index),
                    );
                  }),
                  SizedBox(
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _addMedicine,
                      icon: const Icon(Icons.add),
                      label: const Text('Add Another Medicine'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    color: const Color(0xFFF3F5FF),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(color: Colors.blue.shade200),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Total Amount',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '₹$_totalAmount',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF1A237E),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed: _saving ? null : _previewBill,
                            icon: const Icon(Icons.remove_red_eye_outlined),
                            label: const Text('Preview'),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: _saving ? null : _saveBill,
                            icon: const Icon(Icons.save),
                            label: const Text('Save Bill'),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }
}
