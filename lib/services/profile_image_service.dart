import 'package:shared_preferences/shared_preferences.dart';

class ProfileImageService {
  ProfileImageService._();
  static final ProfileImageService instance = ProfileImageService._();

  static String _key(String uid) => 'profile_image.$uid';

  Future<void> saveImagePath({required String uid, required String path}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(uid), path);
  }

  Future<String?> loadImagePath({required String uid}) async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_key(uid));
    if (path == null || path.trim().isEmpty) {
      return null;
    }
    return path;
  }

  Future<void> clearImagePath({required String uid}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(uid));
  }
}
