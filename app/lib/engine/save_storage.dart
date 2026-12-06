import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Persistência leve em localStorage (Web) / SharedPreferences para
/// salvar a run ativa, o Cemitério de Personagens e cadáveres deixados nas masmorras.
class SaveStorage {
  static const String _keyActiveRun = 'nq_active_run_v1';
  static const String _keyCemetery = 'nq_cemetery_v1';
  static const String _keyCorpses = 'nq_corpses_v1';

  Future<void> saveActiveRun(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyActiveRun, jsonEncode(data));
  }

  Future<Map<String, dynamic>?> loadActiveRun() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyActiveRun);
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearActiveRun() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyActiveRun);
  }

  Future<void> saveCemetery(List<Map<String, dynamic>> entries) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCemetery, jsonEncode(entries));
  }

  Future<List<Map<String, dynamic>>> loadCemetery() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyCemetery);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCorpses(List<Map<String, dynamic>> corpses) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCorpses, jsonEncode(corpses));
  }

  Future<List<Map<String, dynamic>>> loadCorpses() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyCorpses);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List<dynamic>).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }
}
