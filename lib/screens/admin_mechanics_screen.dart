import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../data/database/database_helper.dart';

class AdminMechanicsScreen extends StatefulWidget {
  @override
  _AdminMechanicsScreenState createState() => _AdminMechanicsScreenState();
}

class _AdminMechanicsScreenState extends State<AdminMechanicsScreen> {
  final DatabaseHelper _db = DatabaseHelper();
  List<Map<String, dynamic>> _mechanics = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMechanics();
  }

  Future<void> _loadMechanics() async {
    setState(() => _isLoading = true);
    final mechanics = await _db.getMechanics();
    setState(() {
      _mechanics = mechanics;
      _isLoading = false;
    });
  }

  Future<void> _addOrEditMechanic([Map<String, dynamic>? existing]) async {
    final isEditing = existing != null;
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final phoneCtrl = TextEditingController(text: existing?['phone'] ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(isEditing ? 'Edit Mechanic' : 'Add Mechanic'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: InputDecoration(labelText: 'Name*')),
            TextField(controller: phoneCtrl, decoration: InputDecoration(labelText: 'Phone')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final now = DateTime.now().millisecondsSinceEpoch;
              if (isEditing) {
                await _db.update('mechanics', {
                  'id': existing!['id'],
                  'name': name,
                  'phone': phoneCtrl.text.trim(),
                  'updated_at': now,
                });
              } else {
                await _db.insert('mechanics', {
                  'id': Uuid().v4(),
                  'name': name,
                  'phone': phoneCtrl.text.trim(),
                  'created_at': now,
                  'updated_at': now,
                });
              }
              Navigator.pop(context, true);
            },
            child: Text('Save'),
          ),
        ],
      ),
    );
    if (result == true) await _loadMechanics();
  }

  Future<void> _deleteMechanic(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete Mechanic'),
        content: Text('Are you sure? This will affect past sales.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await _db.delete('mechanics', id);
      await _loadMechanics();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Manage Mechanics')),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _mechanics.length,
              itemBuilder: (ctx, index) {
                final mech = _mechanics[index];
                return ListTile(
                  title: Text(mech['name']),
                  subtitle: Text(mech['phone'] ?? 'No phone'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Icons.edit),
                        onPressed: () => _addOrEditMechanic(mech),
                      ),
                      IconButton(
                        icon: Icon(Icons.delete, color: Colors.red),
                        onPressed: () => _deleteMechanic(mech['id']),
                      ),
                    ],
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addOrEditMechanic(),
        child: Icon(Icons.add),
        tooltip: 'Add mechanic',
      ),
    );
  }
}
