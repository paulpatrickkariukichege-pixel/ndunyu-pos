import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/database/database_helper.dart';

class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  static SyncService get instance => _instance;

  static const String _keyPocketBaseUrl = 'pocketbase_url';
  static const String defaultUrl = 'https://pocketbase-railway-production-eb9c.up.railway.app';

  Timer? _timer;
  bool _isSyncing = false;
  final DatabaseHelper _db = DatabaseHelper();

  Future<String> getPocketBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyPocketBaseUrl) ?? defaultUrl;
  }

  Future<void> setPocketBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPocketBaseUrl, url);
  }

  void startPeriodicSync({Duration interval = const Duration(seconds: 30)}) {
    _timer?.cancel();
    _timer = Timer.periodic(interval, (timer) async {
      await _runSyncIfOnline();
    });
  }

  void stopPeriodicSync() {
    _timer?.cancel();
    _timer = null;
  }

  Future<void> _runSyncIfOnline() async {
    if (_isSyncing) return;
    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) return;
    _isSyncing = true;
    try {
      final url = await getPocketBaseUrl();
      await _db.processSyncQueue(url);
      await _db.pullSalesFromCloud(url);
      await _db.pullInventoryFromCloud(url);
      print('Sync completed (push + pull)');
    } catch (e) {
      print('Sync error: $e');
    } finally {
      _isSyncing = false;
    }
  }

  Future<void> syncNow() async {
    await _runSyncIfOnline();
  }

  void dispose() {
    _timer?.cancel();
  }
}
