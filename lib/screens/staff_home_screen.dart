import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../auth/auth_service.dart';
import 'login_screen.dart';
import 'change_password_screen.dart';
import 'staff_inventory_screen.dart';
import 'pending_payments_screen.dart';
import '../providers/cart_provider.dart';

class StaffHomeScreen extends StatelessWidget {
  final AuthService _auth = AuthService();

  Future<void> _logout(BuildContext context) async {
    await _auth.logout();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CartProvider(),
      child: Scaffold(
        appBar: AppBar(title: Text('Staff POS')),
        drawer: Drawer(
          child: ListView(
            children: [
              DrawerHeader(
                child: Text('Menu'),
                decoration: BoxDecoration(color: Colors.green),
              ),
              ListTile(
                title: Text('Pending Payments'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => PendingPaymentsScreen()),
                  );
                },
              ),
              ListTile(
                title: Text('Change Password'),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ChangePasswordScreen()),
                  );
                },
              ),
              ListTile(
                title: Text('Logout'),
                onTap: () => _logout(context),
              ),
            ],
          ),
        ),
        body: StaffInventoryScreen(),
      ),
    );
  }
}
