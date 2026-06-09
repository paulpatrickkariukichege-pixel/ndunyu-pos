import 'package:flutter/material.dart';
import '../auth/auth_service.dart';

class UserManagementScreen extends StatefulWidget {
  @override
  _UserManagementScreenState createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  final AuthService _auth = AuthService();
  List<Map<String, dynamic>> _users = [];
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
    _loadUsers();
  }

  Future<void> _loadCurrentUser() async {
    final id = await _auth.getCurrentUserId();
    setState(() => _currentUserId = id);
  }

  Future<void> _loadUsers() async {
    final users = await _auth.getAllUsers();
    setState(() => _users = users);
  }

  Future<void> _addUser() async {
    final TextEditingController usernameController = TextEditingController();
    final TextEditingController passwordController = TextEditingController();
    String selectedRole = 'staff'; // default

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Create User'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: usernameController, decoration: const InputDecoration(labelText: 'Username')),
            TextField(controller: passwordController, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: selectedRole,
              items: const [
                DropdownMenuItem(value: 'staff', child: Text('Staff')),
                DropdownMenuItem(value: 'admin', child: Text('Admin')),
              ],
              onChanged: (v) => selectedRole = v!,
              decoration: const InputDecoration(labelText: 'Role'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final username = usernameController.text.trim();
              final password = passwordController.text.trim();
              if (username.isNotEmpty && password.isNotEmpty) {
                await _auth.createUser(username, password, selectedRole);
                Navigator.pop(context);
                _loadUsers();
              }
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  Future<void> _resetPassword(String userId) async {
    final TextEditingController newPassController = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Reset Password'),
        content: TextField(controller: newPassController, obscureText: true, decoration: InputDecoration(labelText: 'New Password')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final newPassword = newPassController.text.trim();
              if (newPassword.isNotEmpty) {
                await _auth.resetUserPassword(userId, newPassword);
                Navigator.pop(context);
                _loadUsers();
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Password reset successfully')));
              }
            },
            child: Text('Reset'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteUser(String userId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete User'),
        content: Text('Are you sure? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await _auth.deleteUser(userId);
      _loadUsers();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('User Management')),
      body: ListView.builder(
        itemCount: _users.length,
        itemBuilder: (ctx, index) {
          final user = _users[index];
          final isCurrentUser = user['id'] == _currentUserId;
          return ListTile(
            title: Text(user['username']),
            subtitle: Text('Role: ${user['role']}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: Icon(Icons.lock_reset),
                  onPressed: () => _resetPassword(user['id']),
                  tooltip: 'Reset password',
                ),
                if (!isCurrentUser && user['role'] != 'admin')
                  IconButton(
                    icon: Icon(Icons.delete, color: Colors.red),
                    onPressed: () => _deleteUser(user['id']),
                    tooltip: 'Delete user',
                  ),
              ],
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addUser,
        child: Icon(Icons.add),
        tooltip: 'Add user',
      ),
    );
  }
}
