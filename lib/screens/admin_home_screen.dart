import 'package:flutter/material.dart';
import '../auth/auth_service.dart';
import 'login_screen.dart';
import 'user_management_screen.dart';
import 'change_password_screen.dart';
import 'admin_inventory_screen.dart';
import 'admin_mechanics_screen.dart';
import 'reports_screen.dart';
import 'pending_payments_screen.dart';
import '../services/sync_service.dart';
import '../data/database/database_helper.dart';

class AdminHomeScreen extends StatelessWidget {
  AdminHomeScreen();

  final AuthService _auth = AuthService();

  Future<void> _logout(BuildContext context) async {
    await _auth.logout();
    if (context.mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.cloud_upload),
            onPressed: () async {
              await SyncService.instance.syncNow();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Sync triggered manually')),
                );
              }
            },
            tooltip: 'Sync now',
          ),
        ],
      ),
      drawer: Drawer(
        child: ListView(
          children: [
            const DrawerHeader(
              child: Text('Menu'),
              decoration: BoxDecoration(color: Colors.blue),
            ),
            ListTile(
              title: const Text('User Management'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => UserManagementScreen()),
                );
              },
            ),
            ListTile(
              title: const Text('Inventory Management'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AdminInventoryScreen()),
                );
              },
            ),
            ListTile(
              title: const Text('Pending Payments'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => PendingPaymentsScreen()),
                );
              },
            ),
            ListTile(
              title: const Text('Manage Mechanics'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AdminMechanicsScreen()),
                );
              },
            ),
            ListTile(
              title: const Text('Reports'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ReportsScreen()),
                );
              },
            ),
            ListTile(
              title: const Text('Change Password'),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ChangePasswordScreen()),
                );
              },
            ),
            ListTile(
              title: const Text('Logout'),
              onTap: () => _logout(context),
            ),
          ],
        ),
      ),
      body: FutureBuilder<List<dynamic>>(
        future: Future.wait([
          DatabaseHelper().getInventory(),
          DatabaseHelper().query('sales', where: 'sale_date >= ?', whereArgs: [DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch]),
        ]),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final items = snapshot.data![0] as List<Map<String, dynamic>>;
          final todaySales = snapshot.data![1] as List<Map<String, dynamic>>;
          double todayTotal = 0;
          for (var sale in todaySales) {
            todayTotal += (sale['total_amount'] as num).toDouble();
          }
          final lowStockItems = items.where((item) => (item['quantity'] as num) <= 10).toList();
          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: ListView(
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        const Text('Today\'s Summary', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        Text('Total Sales: KSh ${todayTotal.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18)),
                        Text('Number of Sales: ${todaySales.length}', style: const TextStyle(fontSize: 18)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Low Stock Alert (≤10 units)', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 10),
                        if (lowStockItems.isEmpty)
                          const Text('All items have sufficient stock.')
                        else
                          Column(
                            children: lowStockItems.map((item) => ListTile(
                              title: Text(item['name']),
                              subtitle: Text('Current stock: ${item['quantity']}'),
                              trailing: const Text('Reorder soon', style: TextStyle(color: Colors.red)),
                            )).toList(),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
