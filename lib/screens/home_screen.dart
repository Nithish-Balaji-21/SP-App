import 'package:flutter/material.dart';

import '../db/database_helper.dart';
import '../models/store_info.dart';
import 'bill_booklet_screen.dart';
import 'new_bill_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  StoreInfo _storeInfo = const StoreInfo();

  @override
  void initState() {
    super.initState();
    _loadStoreInfo();
  }

  Future<void> _loadStoreInfo() async {
    final info = await DatabaseHelper.instance.getStoreInfo();
    if (mounted) setState(() => _storeInfo = info);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _storeInfo.shopName,
          style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.1),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          children: [
            // Button 1: New Bill
            _actionCard(
              context,
              title: 'New Bill',
              icon: Icons.add_circle,
              color: const Color(0xFF1A237E),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const NewBillScreen()),
                );
                _loadStoreInfo();
              },
            ),
            const SizedBox(height: 18),

            // Button 2: Bill Booklet
            _actionCard(
              context,
              title: 'Bill Booklet',
              icon: Icons.menu_book_rounded,
              color: const Color(0xFF00796B),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const BillBookletScreen()),
                );
                _loadStoreInfo();
              },
            ),
            const SizedBox(height: 18),

            // Button 3: Settings
            _actionCard(
              context,
              title: 'Settings',
              icon: Icons.settings,
              color: const Color(0xFF5E35B1),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
                _loadStoreInfo();
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 32, color: color),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: Colors.grey.shade400,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
