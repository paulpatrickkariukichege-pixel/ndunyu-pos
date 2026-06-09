import 'package:bcrypt/bcrypt.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../data/database/database_helper.dart';

class AuthService {
  static const String _keyUserId = 'user_id';
  static const String _keyUserRole = 'user_role';
  static const String _keyUsername = 'username';

  final DatabaseHelper _db = DatabaseHelper();
  final Uuid _uuid = Uuid();

  /// Hash a plain text password using bcrypt
  String hashPassword(String password) {
    return BCrypt.hashpw(password, BCrypt.gensalt());
  }

  /// Verify a password against a stored hash
  bool verifyPassword(String plainPassword, String hash) {
    return BCrypt.checkpw(plainPassword, hash);
  }

  /// Login: returns user data map if success, null otherwise
  Future<Map<String, dynamic>?> login(String username, String password) async {
    final user = await _db.getUserByUsername(username);
    if (user == null) return null;

    final passwordHash = user['password_hash'];
    if (verifyPassword(password, passwordHash)) {
      // Save session
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyUserId, user['id']);
      await prefs.setString(_keyUserRole, user['role']);
      await prefs.setString(_keyUsername, user['username']);
      return user;
    }
    return null;
  }

  /// Logout – clear session
  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUserId);
    await prefs.remove(_keyUserRole);
    await prefs.remove(_keyUsername);
  }

  /// Check if a user is already logged in (session exists)
  Future<bool> isLoggedIn() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_keyUserId);
  }

  /// Get the current session role (returns 'admin' or 'staff')
  Future<String?> getCurrentRole() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserRole);
  }

  /// Get current user ID
  Future<String?> getCurrentUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyUserId);
  }

  /// Seed a default admin user if the users table is empty
  Future<void> seedDefaultAdmin() async {
    final isEmpty = await _db.isUsersTableEmpty();
    if (isEmpty) {
      final hashed = hashPassword('admin123');
      final now = DateTime.now().millisecondsSinceEpoch;
      final adminId = _uuid.v4();

      await _db.insert('users', {
        'id': adminId,
        'username': 'admin',
        'role': 'admin',
        'password_hash': hashed,
        'created_at': now,
        'updated_at': now,
      });
      print('Default admin created: username=admin, password=admin123');
    }
  }

  /// Change own password – requires verification of old password
  Future<bool> changeOwnPassword(String userId, String oldPassword, String newPassword) async {
    final db = DatabaseHelper();
    final user = await db.query('users', where: 'id = ?', whereArgs: [userId]);
    if (user.isEmpty) return false;
    final storedHash = user.first['password_hash'];
    if (!verifyPassword(oldPassword, storedHash)) return false;

    final newHash = hashPassword(newPassword);
    await db.update('users', {
      'id': userId,
      'password_hash': newHash,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    });
    return true;
  }

  /// Admin only – reset any user's password (without old password check)
  Future<bool> resetUserPassword(String userId, String newPassword) async {
    final newHash = hashPassword(newPassword);
    final db = DatabaseHelper();
    await db.update('users', {
      'id': userId,
      'password_hash': newHash,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    });
    return true;
  }

  /// Admin only – create a new staff user
  Future<void> createStaffUser(String username, String password) async {
    final hashed = hashPassword(password);
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = _uuid.v4();
    await DatabaseHelper().insert('users', {
      'id': id,
      'username': username.toLowerCase(),
      'role': 'staff',
      'password_hash': hashed,
      'created_at': now,
      'updated_at': now,
    });
  }

  /// Admin only – create a new user with specified role
  Future<void> createUser(String username, String password, String role) async {
    final hashed = hashPassword(password);
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = _uuid.v4();
    await DatabaseHelper().insert('users', {
      'id': id,
      'username': username.toLowerCase(),
      'role': role,
      'password_hash': hashed,
      'created_at': now,
      'updated_at': now,
    });
  }

  /// Get all users (admin only)
  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final db = DatabaseHelper();
    return await db.query('users');
  }

  /// Delete a user (admin only – cannot delete own account)
  Future<void> deleteUser(String userId) async {
    await DatabaseHelper().delete('users', userId);
  }
}
