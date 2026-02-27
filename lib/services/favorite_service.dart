import 'package:shared_preferences/shared_preferences.dart';

class FavoriteService {
  static const String _key = 'favorites';

  // สลับสถานะ Favorite
  static Future<void> toggleFavorite(String id) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> favs = prefs.getStringList(_key) ?? [];
    if (favs.contains(id)) {
      favs.remove(id);
    } else {
      favs.add(id);
    }
    await prefs.setStringList(_key, favs);
  }

  // เช็คว่าเป็นตัวที่ชอบไหม
  static Future<bool> isFavorite(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final favs = prefs.getStringList(_key) ?? [];
    return favs.contains(id);
  }

  // ดึงรายการ ID ที่ชอบทั้งหมด
  static Future<List<String>> getFavoriteIds() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key) ?? [];
  }
}