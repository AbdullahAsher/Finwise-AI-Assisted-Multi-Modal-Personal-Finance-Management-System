import 'package:shared_preferences/shared_preferences.dart';

/// Local notification toggle storage (no push backend).
class NotificationPrefsService {
  NotificationPrefsService._();
  static final NotificationPrefsService instance = NotificationPrefsService._();

  static const _prefix = 'notif_pref.';

  static const keys = <String>[];

  String _storageKey(String label) => '$_prefix$label';

  Future<Map<String, bool>> loadAll() async {
    final prefs = await SharedPreferences.getInstance();
    final out = <String, bool>{};
    for (final k in keys) {
      out[k] = prefs.getBool(_storageKey(k)) ?? _defaultFor(k);
    }
    return out;
  }

  bool _defaultFor(String label) {
    switch (label) {
      case 'Transaction Update':
      case 'Expense Reminder':
      case 'Budget Notifications':
      case 'Low Balance Alerts':
        return false;
      default:
        return true;
    }
  }

  Future<void> save(String label, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_storageKey(label), value);
  }
}
