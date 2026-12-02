import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/store_info.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  final TextEditingController _patientSearchController =
      TextEditingController();
  final TextEditingController _doctorSearchController = TextEditingController();
  final TextEditingController _medicineSearchController =
      TextEditingController();

  // Shop / Pharmacy details controllers
  final TextEditingController _shopNameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _dlNoController = TextEditingController();

  List<String> _patients = [];
  List<String> _doctors = [];
  List<String> _medicines = [];

  bool _loading = true;
  bool _savingShop = false;

  // Multi-selection for bulk deletion in current tab
  bool _isSelectionMode = false;
  final Set<String> _selectedItems = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_onTabChanged);
    _initialLoad();
  }

  void _onTabChanged() {
    if (_isSelectionMode) {
      setState(() {
        _isSelectionMode = false;
        _selectedItems.clear();
      });
    }
  }

  @override
  void dispose() {
    _tabController.removeListener(_onTabChanged);
    _tabController.dispose();
    _patientSearchController.dispose();
    _doctorSearchController.dispose();
    _medicineSearchController.dispose();
    _shopNameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _dlNoController.dispose();
    super.dispose();
  }

  Future<void> _initialLoad() async {
    setState(() => _loading = true);
    try {
      final p = await DatabaseHelper.instance.getPatients();
      final d = await DatabaseHelper.instance.getDoctors();
      final m = await DatabaseHelper.instance.getMedicines();
      final storeInfo = await DatabaseHelper.instance.getStoreInfo();

      if (!mounted) return;
      setState(() {
        _patients = p;
        _doctors = d;
        _medicines = m;
        _shopNameController.text = storeInfo.shopName;
        _addressController.text = storeInfo.address;
        _phoneController.text = storeInfo.phone;
        _dlNoController.text = storeInfo.dlNo;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  // Smooth search without unmounting or setting _loading = true
  Future<void> _searchPatients() async {
    try {
      final query = _patientSearchController.text.trim();
      final p = await DatabaseHelper.instance.getPatients(search: query);
      if (!mounted) return;
      setState(() => _patients = p);
    } catch (_) {}
  }

  Future<void> _searchDoctors() async {
    try {
      final query = _doctorSearchController.text.trim();
      final d = await DatabaseHelper.instance.getDoctors(search: query);
      if (!mounted) return;
      setState(() => _doctors = d);
    } catch (_) {}
  }

  Future<void> _searchMedicines() async {
    try {
      final query = _medicineSearchController.text.trim();
      final m = await DatabaseHelper.instance.getMedicines(search: query);
      if (!mounted) return;
      setState(() => _medicines = m);
    } catch (_) {}
  }

  Future<void> _saveShopDetails() async {
    setState(() => _savingShop = true);
    final info = StoreInfo(
      shopName: _shopNameController.text.trim().isEmpty
          ? 'STATE PHARMACY'
          : _shopNameController.text.trim(),
      address: _addressController.text.trim(),
      phone: _phoneController.text.trim(),
      dlNo: _dlNoController.text.trim(),
    );
    await DatabaseHelper.instance.saveStoreInfo(info);
    if (!mounted) return;
    setState(() => _savingShop = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Shop details saved! Bills and prints will use these details.'),
        backgroundColor: Color(0xFF2E7D32),
      ),
    );
  }

  // --- Multi-Selection / Bulk Deletion Handlers ---
  List<String> get _currentTabItems {
    switch (_tabController.index) {
      case 0:
        return _patients;
      case 1:
        return _doctors;
      case 2:
        return _medicines;
      default:
        return [];
    }
  }

  void _toggleItemSelection(String item) {
    setState(() {
      if (_selectedItems.contains(item)) {
        _selectedItems.remove(item);
        if (_selectedItems.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedItems.add(item);
      }
    });
  }

  void _toggleSelectAll() {
    final items = _currentTabItems;
    setState(() {
      if (_selectedItems.length == items.length) {
        _selectedItems.clear();
        _isSelectionMode = false;
      } else {
        _selectedItems.clear();
        _selectedItems.addAll(items);
      }
    });
  }

  void _cancelSelection() {
    setState(() {
      _selectedItems.clear();
      _isSelectionMode = false;
    });
  }

  Future<void> _deleteSelectedItems() async {
    if (_selectedItems.isEmpty) return;

    final count = _selectedItems.length;
    final tabName = _tabController.index == 0
        ? 'patient'
        : _tabController.index == 1
            ? 'doctor'
            : 'medicine';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $tabName${count == 1 ? '' : 's'}'),
        content: Text('Delete $count selected $tabName${count == 1 ? '' : 's'}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      final toDelete = _selectedItems.toList();
      setState(() {
        _selectedItems.clear();
        _isSelectionMode = false;
      });

      if (_tabController.index == 0) {
        await DatabaseHelper.instance.deletePatients(toDelete);
        await _searchPatients();
      } else if (_tabController.index == 1) {
        await DatabaseHelper.instance.deleteDoctors(toDelete);
        await _searchDoctors();
      } else if (_tabController.index == 2) {
        await DatabaseHelper.instance.deleteMedicines(toDelete);
        await _searchMedicines();
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Deleted $count $tabName${count == 1 ? '' : 's'}.')),
        );
      }
    }
  }

  // --- Add Item Dialog ---
  Future<void> _showAddDialog({
    required String title,
    required String label,
    required Future<void> Function(String) onSave,
    required VoidCallback onRefresh,
  }) async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            textCapitalization: TextCapitalization.words,
            autofocus: true,
            decoration: InputDecoration(
              labelText: label,
              border: const OutlineInputBorder(),
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Enter a valid name' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (confirmed == true && controller.text.trim().isNotEmpty) {
      await onSave(controller.text.trim());
      onRefresh();
    }
    controller.dispose();
  }

  // --- Edit Item Dialog ---
  Future<void> _showEditDialog({
    required String title,
    required String initialValue,
    required Future<void> Function(String oldName, String newName) onSave,
    required VoidCallback onRefresh,
  }) async {
    final controller = TextEditingController(text: initialValue);
    final formKey = GlobalKey<FormState>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: controller,
            textCapitalization: TextCapitalization.characters,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Name',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? 'Enter a valid name' : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (confirmed == true && controller.text.trim().isNotEmpty) {
      final newName = controller.text.trim();
      if (newName != initialValue) {
        await onSave(initialValue, newName);
        onRefresh();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Updated to "$newName".')),
          );
        }
      }
    }
    controller.dispose();
  }

  // --- Bulk Paste Medicines ---
  Future<void> _showBulkAddMedicinesDialog() async {
    final controller = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Paste Medicines List'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Paste medicine names separated by new lines or commas:',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                maxLines: 8,
                decoration: const InputDecoration(
                  hintText: 'Dolo 650\nCalpol 500\nAzithral 500\n...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Import All'),
          ),
        ],
      ),
    );

    if (confirmed == true && controller.text.trim().isNotEmpty) {
      final text = controller.text;
      final names = text
          .split(RegExp(r'[\r\n,]+'))
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      final count = await DatabaseHelper.instance.addMedicinesBulk(names);
      await _searchMedicines();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Successfully imported $count medicines.')),
        );
      }
    }
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _isSelectionMode
          ? AppBar(
              backgroundColor: const Color(0xFF1A237E),
              leading: IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Cancel',
                onPressed: _cancelSelection,
              ),
              title: Text('${_selectedItems.length} Selected'),
              actions: [
                IconButton(
                  icon: Icon(
                    _selectedItems.length == _currentTabItems.length &&
                            _currentTabItems.isNotEmpty
                        ? Icons.deselect
                        : Icons.select_all,
                  ),
                  tooltip: _selectedItems.length == _currentTabItems.length
                      ? 'Deselect All'
                      : 'Select All',
                  onPressed: _toggleSelectAll,
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Delete Selected',
                  onPressed: _selectedItems.isEmpty ? null : _deleteSelectedItems,
                ),
              ],
            )
          : AppBar(
              title: const Text('Settings'),
              bottom: TabBar(
                controller: _tabController,
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                tabs: const [
                  Tab(
                    icon: Tooltip(
                      message: 'Patients',
                      child: Icon(Icons.people_alt, size: 24),
                    ),
                  ),
                  Tab(
                    icon: Tooltip(
                      message: 'Doctors',
                      child: Icon(Icons.medical_services, size: 24),
                    ),
                  ),
                  Tab(
                    icon: Tooltip(
                      message: 'Medicines',
                      child: Icon(Icons.medication, size: 24),
                    ),
                  ),
                  Tab(
                    icon: Tooltip(
                      message: 'Shop Details',
                      child: Icon(Icons.storefront, size: 24),
                    ),
                  ),
                ],
              ),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildListTab(
                  categoryTitle: 'Patients (${_patients.length})',
                  searchController: _patientSearchController,
                  hintText: 'Search patients...',
                  items: _patients,
                  onSearchChanged: _searchPatients,
                  onAdd: () => _showAddDialog(
                    title: 'Add Patient',
                    label: 'Patient Name',
                    onSave: (name) =>
                        DatabaseHelper.instance.rememberPatientName(name),
                    onRefresh: _searchPatients,
                  ),
                  onEdit: (oldName) => _showEditDialog(
                    title: 'Edit Patient Name',
                    initialValue: oldName,
                    onSave: (oldVal, newVal) =>
                        DatabaseHelper.instance.updatePatient(oldVal, newVal),
                    onRefresh: _searchPatients,
                  ),
                ),
                _buildListTab(
                  categoryTitle: 'Doctors (${_doctors.length})',
                  searchController: _doctorSearchController,
                  hintText: 'Search doctors...',
                  items: _doctors,
                  onSearchChanged: _searchDoctors,
                  onAdd: () => _showAddDialog(
                    title: 'Add Doctor',
                    label: 'Doctor Name (e.g. Dr. Ramesh, MBBS)',
                    onSave: (name) =>
                        DatabaseHelper.instance.rememberDoctorName(name),
                    onRefresh: _searchDoctors,
                  ),
                  onEdit: (oldName) => _showEditDialog(
                    title: 'Edit Doctor Name',
                    initialValue: oldName,
                    onSave: (oldVal, newVal) =>
                        DatabaseHelper.instance.updateDoctor(oldVal, newVal),
                    onRefresh: _searchDoctors,
                  ),
                ),
                _buildListTab(
                  categoryTitle: 'Medicines (${_medicines.length})',
                  searchController: _medicineSearchController,
                  hintText: 'Search medicines...',
                  items: _medicines,
                  onSearchChanged: _searchMedicines,
                  bulkAction: IconButton(
                    tooltip: 'Paste Medicine Names (Bulk Import)',
                    icon: const Icon(Icons.paste_outlined),
                    onPressed: _showBulkAddMedicinesDialog,
                  ),
                  onAdd: () => _showAddDialog(
                    title: 'Add Medicine Name',
                    label: 'Medicine Name (e.g. Dolo 650)',
                    onSave: (name) =>
                        DatabaseHelper.instance.rememberMedicineName(name),
                    onRefresh: _searchMedicines,
                  ),
                  onEdit: (oldName) => _showEditDialog(
                    title: 'Edit Medicine Name',
                    initialValue: oldName,
                    onSave: (oldVal, newVal) =>
                        DatabaseHelper.instance.updateMedicine(oldVal, newVal),
                    onRefresh: _searchMedicines,
                  ),
                ),
                _buildShopDetailsTab(),
              ],
            ),
    );
  }

  Widget _buildShopDetailsTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Shop & Bill Header Settings',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1A237E),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'These details will automatically appear on cash bills and printouts.',
          style: TextStyle(fontSize: 13, color: Colors.grey),
        ),
        const SizedBox(height: 18),
        TextFormField(
          controller: _shopNameController,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Shop / Pharmacy Name',
            hintText: 'e.g. STATE PHARMACY',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.store),
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _addressController,
          maxLines: 2,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Shop Address',
            hintText: 'e.g. 10, Kamarajar Bus Stand, Dindigul.',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Phone Number',
            hintText: 'e.g. +91 9865605061',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.phone_outlined),
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _dlNoController,
          textCapitalization: TextCapitalization.characters,
          decoration: const InputDecoration(
            labelText: 'Drug License No. (DL No.)',
            hintText: 'e.g. DL.No:2561 / MDU 20-21',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 50,
          child: ElevatedButton.icon(
            onPressed: _savingShop ? null : _saveShopDetails,
            icon: _savingShop
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save),
            label: const Text('Save Shop Details'),
          ),
        ),
      ],
    );
  }

  Widget _buildListTab({
    required String categoryTitle,
    required TextEditingController searchController,
    required String hintText,
    required List<String> items,
    required VoidCallback onSearchChanged,
    required VoidCallback onAdd,
    void Function(String)? onEdit,
    Widget? bulkAction,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(
            categoryTitle,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1A237E),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: searchController,
                  decoration: InputDecoration(
                    hintText: hintText,
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              searchController.clear();
                              onSearchChanged();
                            },
                          )
                        : null,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) => onSearchChanged(),
                ),
              ),
              if (bulkAction != null) ...[
                const SizedBox(width: 8),
                bulkAction,
              ],
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Add',
                onPressed: onAdd,
                icon: const Icon(Icons.add),
              ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? const Center(child: Text('No names found.'))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final name = items[index];
                    final isSelected = _selectedItems.contains(name);

                    return ListTile(
                      tileColor: isSelected ? const Color(0xFFE8EAF6) : null,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      leading: _isSelectionMode
                          ? Checkbox(
                              value: isSelected,
                              onChanged: (_) => _toggleItemSelection(name),
                            )
                          : null,
                      title: Text(
                        name,
                        style: TextStyle(
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      trailing: !_isSelectionMode && onEdit != null
                          ? IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              tooltip: 'Edit Name',
                              color: const Color(0xFF1A237E),
                              onPressed: () => onEdit(name),
                            )
                          : null,
                      onTap: () {
                        if (_isSelectionMode) {
                          _toggleItemSelection(name);
                        } else if (onEdit != null) {
                          onEdit(name);
                        }
                      },
                      onLongPress: () {
                        setState(() {
                          _isSelectionMode = true;
                          _toggleItemSelection(name);
                        });
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
