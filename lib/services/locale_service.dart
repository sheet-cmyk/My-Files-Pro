import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LocaleService {
  static final notifier = ValueNotifier<Locale>(const Locale('ar'));

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('locale');
    if (saved != null) {
      notifier.value = Locale(saved);
    } else {
      final deviceCode =
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      final code = ['ar', 'en', 'de'].contains(deviceCode) ? deviceCode : 'en';
      notifier.value = Locale(code);
      await prefs.setString('locale', code);
    }
  }

  static Future<void> setLocale(String code) async {
    notifier.value = Locale(code);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('locale', code);
  }
}
