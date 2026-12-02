import 'package:flutter/material.dart';

import '../models/bill.dart';
import 'autocomplete_text_field.dart';

class MedicineRowWidget extends StatefulWidget {
  const MedicineRowWidget({
    super.key,
    required this.index,
    required this.item,
    required this.medicineOptions,
    required this.onChanged,
    required this.onDelete,
  });

  final int index;
  final BillItem item;
  final List<String> medicineOptions;
  final ValueChanged<BillItem> onChanged;
  final VoidCallback onDelete;

  @override
  State<MedicineRowWidget> createState() => _MedicineRowWidgetState();
}

class _MedicineRowWidgetState extends State<MedicineRowWidget> {
  late final TextEditingController _qtyController;
  late final TextEditingController _nameController;
  late final TextEditingController _batchController;
  late final TextEditingController _amountController;

  @override
  void initState() {
    super.initState();
    _qtyController = TextEditingController(
      text: widget.item.qty <= 0 ? '' : widget.item.qty.toString(),
    );
    _nameController = TextEditingController(text: widget.item.name);
    _batchController = TextEditingController(text: widget.item.batchEd);
    _amountController = TextEditingController(
      text: widget.item.amount <= 0 ? '' : widget.item.amount.toString(),
    );
  }

  @override
  void didUpdateWidget(covariant MedicineRowWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final qtyText = widget.item.qty <= 0 ? '' : widget.item.qty.toString();
    if (_qtyController.text != qtyText) {
      _qtyController.text = qtyText;
    }
    if (_nameController.text != widget.item.name) {
      _nameController.text = widget.item.name;
    }
    if (_batchController.text != widget.item.batchEd) {
      _batchController.text = widget.item.batchEd;
    }
    final amountText =
        widget.item.amount <= 0 ? '' : widget.item.amount.toString();
    if (_amountController.text != amountText) {
      _amountController.text = amountText;
    }
  }

  @override
  void dispose() {
    _qtyController.dispose();
    _nameController.dispose();
    _batchController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Item ${widget.index + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Delete Item',
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () {
                    FocusManager.instance.primaryFocus?.unfocus();
                    widget.onDelete();
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 72,
                  child: TextFormField(
                    controller: _qtyController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Qty',
                      border: OutlineInputBorder(),
                    ),
                    onTap: () {
                      if (_qtyController.text == '1') {
                        _qtyController.clear();
                      } else {
                        _qtyController.selection = TextSelection(
                          baseOffset: 0,
                          extentOffset: _qtyController.text.length,
                        );
                      }
                    },
                    onChanged: (val) {
                      final trimmed = val.trim();
                      final qty = int.tryParse(trimmed) ??
                          (trimmed.isEmpty ? 0 : 1);
                      widget.onChanged(widget.item.copyWith(qty: qty));
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AutocompleteTextField(
                    controller: _nameController,
                    labelText: 'Medicine Name',
                    hintText: 'Type medicine name',
                    textCapitalization: TextCapitalization.words,
                    optionsBuilder: (textEditingValue) {
                      final query = textEditingValue.text.trim().toLowerCase();
                      if (query.isEmpty) {
                        return widget.medicineOptions.take(25);
                      }
                      return widget.medicineOptions
                          .where((m) => m.toLowerCase().contains(query))
                          .take(25);
                    },
                    onSelected: (selected) {
                      widget.onChanged(widget.item.copyWith(name: selected));
                    },
                    onChanged: (val) {
                      widget.onChanged(widget.item.copyWith(name: val));
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _batchController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Batch No. / ED',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) {
                      widget.onChanged(widget.item.copyWith(batchEd: val));
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _amountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Amount (₹)',
                      hintText: 'Rs',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (val) {
                      final amount = int.tryParse(val.trim()) ?? 0;
                      widget.onChanged(widget.item.copyWith(amount: amount));
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
