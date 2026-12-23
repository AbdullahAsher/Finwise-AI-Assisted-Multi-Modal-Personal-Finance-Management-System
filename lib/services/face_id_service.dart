import 'package:shared_preferences/shared_preferences.dart';

class FaceIdRecord {
  const FaceIdRecord({required this.label});

  final String label;
}

class FaceIdService {
  FaceIdService._();

  static final FaceIdService instance = FaceIdService._();

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs ??= await SharedPreferences.getInstance();
  }

  Future<FaceIdRecord?> loadForUser(String identifier) async {
    await init();
    final label = _prefs?.getString(_storageKey(identifier));
    if (label == null || label.isEmpty) {
      return null;
    }
    return FaceIdRecord(label: label);
  }

  Future<void> saveForUser(String identifier, FaceIdRecord record) async {
    await init();
    await _prefs?.setString(_storageKey(identifier), record.label);
  }

  Future<void> deleteForUser(String identifier) async {
    await init();
    await _prefs?.remove(_storageKey(identifier));
  }

  String _storageKey(String identifier) => 'face_id.$identifier';
}