import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/item.dart';

/// Kayıtları shared_preferences içinde tek bir JSON metni olarak saklar.
class ItemStorage {
  static const _key = 'items';

  /// Kaydedilmiş tüm kayıtları okur. Hiç kayıt yoksa boş liste döner.
  Future<List<Item>> loadItems() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];

    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => Item.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Verilen listenin tamamını kaydeder (öncekinin üzerine yazar).
  Future<void> saveItems(List<Item> items) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_key, raw);
  }
}
