import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';
import 'package:uuid/uuid.dart';
import 'package:dio/dio.dart';
import 'dart:convert';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final documentsDir = await getApplicationDocumentsDirectory();
    final path = join(documentsDir.path, 'ndunyu_pos.db');
    Database db = await openDatabase(
      path,
      version: 6, // bumped to 6 to add payment_status column
      onCreate: _createTables,
      onUpgrade: _onUpgrade,
    );
    // Also ensure column exists for existing v1 databases that are not upgraded (if version already 2 but missing column)
    await _ensurePaymentMethodColumn(db);
    return db;
  }

  Future<void> _ensurePaymentMethodColumn(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(sales)');
    bool hasPaymentMethod = columns.any((col) => col['name'] == 'payment_method');
    if (!hasPaymentMethod) {
      await db.execute('ALTER TABLE sales ADD COLUMN payment_method TEXT CHECK(payment_method IN ("cash","mpesa"))');
    }
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE sales ADD COLUMN payment_method TEXT CHECK(payment_method IN ("cash","mpesa"))');
    }
    if (oldVersion < 3) {
      await db.execute('ALTER TABLE sales ADD COLUMN mpesa_code TEXT');
    }
    if (oldVersion < 4) {
      await db.execute('ALTER TABLE sales ADD COLUMN cash_amount REAL');
      await db.execute('ALTER TABLE sales ADD COLUMN mpesa_amount REAL');
    }
    if (oldVersion < 5) {
      // Remove CHECK constraint from payment_method by recreating the table
      await db.execute('DROP TABLE IF EXISTS sales_temp');
      await db.execute('CREATE TABLE sales_temp AS SELECT * FROM sales');
      await db.execute('DROP TABLE sales');
      await db.execute('''
        CREATE TABLE sales (
          id TEXT PRIMARY KEY,
          cashier_id TEXT NOT NULL,
          mechanic_id TEXT,
          total_amount REAL NOT NULL,
          commission_paid REAL NOT NULL,
          sale_date INTEGER NOT NULL,
          synced INTEGER DEFAULT 0,
          payment_method TEXT,
          mpesa_code TEXT,
          cash_amount REAL,
          mpesa_amount REAL,
          payment_status TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      await db.execute('INSERT INTO sales SELECT id, cashier_id, mechanic_id, total_amount, commission_paid, sale_date, synced, payment_method, mpesa_code, cash_amount, mpesa_amount, created_at, updated_at FROM sales_temp');
      await db.execute('DROP TABLE sales_temp');
    }
    if (oldVersion < 6) {
      await db.execute('ALTER TABLE sales ADD COLUMN payment_status TEXT');
    }
  }

  Future<void> _createTables(Database db, int version) async {
    // Users table
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        username TEXT NOT NULL,
        role TEXT NOT NULL CHECK(role IN ('admin','staff')),
        password_hash TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Inventory items
    await db.execute('''
      CREATE TABLE inventory_items (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        compatibility TEXT,
        buying_price REAL NOT NULL,
        target_selling_price REAL NOT NULL,
        quantity REAL NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Mechanics
    await db.execute('''
      CREATE TABLE mechanics (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        phone TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    // Sales
    // Sales (payment_method no longer constrained)
      await db.execute('''
      CREATE TABLE sales (
        id TEXT PRIMARY KEY,
        cashier_id TEXT NOT NULL,
        mechanic_id TEXT,
        total_amount REAL NOT NULL,
        commission_paid REAL NOT NULL,
        sale_date INTEGER NOT NULL,
        synced INTEGER DEFAULT 0,
        payment_method TEXT,
        mpesa_code TEXT,
        cash_amount REAL,
        mpesa_amount REAL,
        payment_status TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (cashier_id) REFERENCES users(id),
        FOREIGN KEY (mechanic_id) REFERENCES mechanics(id)
      )
    ''');

    // Sale items
    await db.execute('''
      CREATE TABLE sale_items (
        id TEXT PRIMARY KEY,
        sale_id TEXT NOT NULL,
        item_id TEXT NOT NULL,
        quantity REAL NOT NULL,
        buying_price REAL NOT NULL,
        target_selling_price REAL NOT NULL,
        actual_sold_price REAL NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        FOREIGN KEY (sale_id) REFERENCES sales(id),
        FOREIGN KEY (item_id) REFERENCES inventory_items(id)
      )
    ''');

    // Cash logs
    await db.execute('''
      CREATE TABLE cash_logs (
        id TEXT PRIMARY KEY,
        sale_id TEXT,
        mechanic_id TEXT,
        amount REAL NOT NULL,
        type TEXT NOT NULL CHECK(type IN ('commission','cash_in','cash_out')),
        description TEXT,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (sale_id) REFERENCES sales(id),
        FOREIGN KEY (mechanic_id) REFERENCES mechanics(id)
      )
    ''');

    // Sync queue
    await db.execute('''
      CREATE TABLE sync_queue (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        table_name TEXT NOT NULL,
        operation TEXT NOT NULL CHECK(operation IN ('INSERT','UPDATE','DELETE')),
        record_id TEXT NOT NULL,
        data TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        synced INTEGER DEFAULT 0
      )
    ''');
  }

  // ------------------- CRUD with automatic sync queue insertion -------------------
  Future<void> insert(String table, Map<String, dynamic> data, {String? idColumn}) async {
    final db = await database;
    final recordId = data[idColumn ?? 'id'];
    await db.insert(table, data);
    await _queueOperation(table, 'INSERT', recordId, data);
  }

  Future<void> update(String table, Map<String, dynamic> data, {String? idColumn}) async {
    final db = await database;
    final recordId = data[idColumn ?? 'id'];
    await db.update(table, data, where: 'id = ?', whereArgs: [recordId]);
    await _queueOperation(table, 'UPDATE', recordId, data);
  }

  Future<void> delete(String table, String recordId, {String? idColumn}) async {
    final db = await database;
    await db.delete(table, where: 'id = ?', whereArgs: [recordId]);
    await _queueOperation(table, 'DELETE', recordId, {});
  }

  Future<void> _queueOperation(String table, String operation, String recordId, Map<String, dynamic> data) async {
    final db = await database;
    await db.insert('sync_queue', {
      'table_name': table,
      'operation': operation,
      'record_id': recordId,
      'data': jsonEncode(data),
      'created_at': DateTime.now().millisecondsSinceEpoch,
      'synced': 0,
    });
  }

  // ------------------- Sync processing (send to PocketBase) -------------------
  Future<void> processSyncQueue(String pocketBaseUrl) async {
    final db = await database;
    final pending = await db.query('sync_queue', where: 'synced = ?', whereArgs: [0]);
    final dio = Dio();

    for (var entry in pending) {
      final table = entry['table_name'] as String;
      final operation = entry['operation'] as String;
      final recordId = entry['record_id'] as String;
      final data = jsonDecode(entry['data'] as String) as Map<String, dynamic>;

      final pbCollection = _mapTableToPocketBaseCollection(table);
      if (pbCollection == null) continue;

      try {
        final url = '$pocketBaseUrl/api/collections/$pbCollection/records';
        switch (operation) {
          case 'INSERT':
            print('📦 Sending data for $table: $data');
            data.remove('id');
            final response = await dio.post(url, data: data);
            print('✅ Synced INSERT $table: ${response.statusCode}');
            break;
          case 'UPDATE':
            await dio.patch('$url/$recordId', data: data);
            break;
          case 'DELETE':
            await dio.delete('$url/$recordId');
            break;
        }
        await db.update('sync_queue', {'synced': 1}, where: 'id = ?', whereArgs: [entry['id']]);
      } catch (e) {
        if (e is DioException && e.response != null) {
          print('Sync failed for $table/$recordId: ${e.response?.data}');
        } else {
          print('Sync failed for $table/$recordId: $e');
        }
      }
    }
  }

  Future<void> pullSalesFromCloud(String pocketBaseUrl) async {
    final dio = Dio();
    final url = '$pocketBaseUrl/api/collections/sales/records?sort=-updated';
    try {
      final response = await dio.get(url);
      final records = response.data['items'] as List;
      final db = await database;
      for (var record in records) {
        final id = record['id'];
        final existing = await db.query('sales', where: 'id = ?', whereArgs: [id]);
        final remoteUpdated = (record['updated'] as int?) ?? 0;
        if (existing.isEmpty) {
          await db.insert('sales', _mapSaleRemoteToLocal(record));
        } else {
          final localUpdated = existing.first['updated_at'] as int;
          if (remoteUpdated > localUpdated) {
            await db.update('sales', _mapSaleRemoteToLocal(record), where: 'id = ?', whereArgs: [id]);
          }
        }
      }
      print('Pulled ${records.length} sales from cloud');
    } catch (e) {
      print('Pull sales failed: $e');
    }
  }

  Future<void> pullInventoryFromCloud(String pocketBaseUrl) async {
    final dio = Dio();
    final url = '$pocketBaseUrl/api/collections/inventory_items/records?sort=-updated';
    try {
      final response = await dio.get(url);
      final records = response.data['items'] as List;
      final db = await database;
      for (var record in records) {
        final id = record['id'];
        final existing = await db.query('inventory_items', where: 'id = ?', whereArgs: [id]);
        final remoteUpdated = (record['updated'] as int?) ?? 0;
        if (existing.isEmpty) {
          await db.insert('inventory_items', _mapInventoryRemoteToLocal(record));
        } else {
          final localUpdated = existing.first['updated_at'] as int;
          if (remoteUpdated > localUpdated) {
            await db.update('inventory_items', _mapInventoryRemoteToLocal(record), where: 'id = ?', whereArgs: [id]);
          }
        }
      }
      print('Pulled ${records.length} inventory items from cloud');
    } catch (e) {
      print('Pull inventory failed: $e');
    }
  }

  Map<String, dynamic> _mapSaleRemoteToLocal(Map<String, dynamic> remote) {
    return {
      'id': remote['id'],
      'cashier_id': remote['cashier_id'],
      'mechanic_id': remote['mechanic_id'],
      'total_amount': remote['total_amount'],
      'commission_paid': remote['commission_paid'] ?? 0,
      'sale_date': remote['sale_date'],
      'synced': 1,
      'payment_method': remote['payment_method'],
      'mpesa_code': remote['mpesa_code'],
      'cash_amount': remote['cash_amount'],
      'mpesa_amount': remote['mpesa_amount'],
      'payment_status': remote['payment_status'] ?? 'paid',
      'created_at': remote['created_at'],
      'updated_at': remote['updated'] ?? remote['updated_at'],
    };
  }

  Map<String, dynamic> _mapInventoryRemoteToLocal(Map<String, dynamic> remote) {
    return {
      'id': remote['id'],
      'name': remote['name'],
      'compatibility': remote['compatibility'] ?? '',
      'buying_price': remote['buying_price'],
      'target_selling_price': remote['target_selling_price'],
      'quantity': remote['quantity'],
      'created_at': remote['created_at'],
      'updated_at': remote['updated'] ?? remote['updated_at'],
    };
  }

  String? _mapTableToPocketBaseCollection(String localTable) {
    switch (localTable) {
      case 'users':
        return 'app_users';
      case 'inventory_items':
        return 'inventory_items';
      case 'mechanics':
        return 'mechanics';
      case 'sales':
        return 'sales';
      case 'sale_items':
        return 'sale_items';
      case 'cash_logs':
        return 'cash_logs';
      default:
        return null;
    }
  }

  // ------------------- Helper query methods for Phase 3 -------------------
  Future<List<Map<String, dynamic>>> getInventory() async {
    final db = await database;
    return await db.query('inventory_items');
  }

  Future<List<Map<String, dynamic>>> getMechanics() async {
    final db = await database;
    return await db.query('mechanics');
  }

  // For staff – same as getInventory but UI will ignore buying_price
  Future<List<Map<String, dynamic>>> getInventoryForStaff() async {
    return await getInventory();
  }

  Future<void> updateInventoryQuantity(String itemId, double newQuantity) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await update('inventory_items', {
      'id': itemId,
      'quantity': newQuantity,
      'updated_at': now,
    });
  }

  Future<String> insertSale(Map<String, dynamic> saleData) async {
    final db = await database;
    await insert('sales', saleData);
    return saleData['id'];
  }

  Future<void> insertSaleItems(List<Map<String, dynamic>> items) async {
    for (var item in items) {
      await insert('sale_items', item);
    }
  }

  Future<void> insertCashLog(Map<String, dynamic> log) async {
    await insert('cash_logs', log);
  }

  // Generic query method
  Future<List<Map<String, dynamic>>> query(String table, {String? where, List<dynamic>? whereArgs}) async {
    final db = await database;
    return await db.query(table, where: where, whereArgs: whereArgs);
  }

  Future<Map<String, dynamic>?> getUserByUsername(String username) async {
    final db = await database;
    final results = await db.query(
      'users',
      where: 'LOWER(username) = ?',
      whereArgs: [username.toLowerCase()],
    );
    if (results.isEmpty) return null;
    return results.first;
  }

  Future<bool> isUsersTableEmpty() async {
    final db = await database;
    final count = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM users')
    );
    return count == 0;
  }
}
