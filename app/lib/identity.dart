import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Emri i lojtarit dhe një id e përhershme (për t'u rilidhur në të njëjtën lojë).
class Identity {
  static late SharedPreferences _prefs;
  static late String playerId;
  static String name = '';
  static int wins = 0;

  static Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    playerId = _prefs.getString('playerId') ?? _newId();
    await _prefs.setString('playerId', playerId);
    name = _prefs.getString('name') ?? '';
    wins = _prefs.getInt('wins') ?? 0;
  }

  static Future<void> setName(String v) async {
    name = v.trim();
    await _prefs.setString('name', name);
  }

  static Future<void> addWin() async {
    wins++;
    await _prefs.setInt('wins', wins);
  }

  static String _newId() {
    final r = Random.secure();
    return List.generate(16, (_) => r.nextInt(16).toRadixString(16)).join();
  }
}
