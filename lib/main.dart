import 'package:flutter/material.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'auth/auth_service.dart';
import 'screens/login_screen.dart';
import 'screens/admin_home_screen.dart';
import 'screens/staff_home_screen.dart';
import 'services/sync_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  final auth = AuthService();
  await auth.seedDefaultAdmin();

  // Start background sync service (singleton)
  SyncService.instance.startPeriodicSync(interval: Duration(seconds: 10));

  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ndunyu POS',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: FutureBuilder<bool>(
        future: AuthService().isLoggedIn(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          if (snapshot.data == true) {
            return FutureBuilder<String?>(
              future: AuthService().getCurrentRole(),
              builder: (ctx, roleSnap) {
                if (roleSnap.connectionState == ConnectionState.waiting) {
                  return Scaffold(body: Center(child: CircularProgressIndicator()));
                }
                final role = roleSnap.data;
                if (role == 'admin') {
                  return AdminHomeScreen();
                } else {
                  return StaffHomeScreen();
                }
              },
            );
          } else {
            return LoginScreen();
          }
        },
      ),
    );
  }
}

