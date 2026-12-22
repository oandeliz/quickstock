import 'dart:convert';

import 'role_storage_stub.dart'
    if (dart.library.io) 'role_storage_io.dart'
    if (dart.library.js_interop) 'role_storage_web.dart' as impl;

export 'role_storage_stub.dart'
    if (dart.library.io) 'role_storage_io.dart'
    if (dart.library.js_interop) 'role_storage_web.dart';

Future<String?> readUserPref(String key) async {
  final raw = await impl.readUserPrefsJson();
  if (raw == null || raw.trim().isEmpty) return null;
  try {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded[key]?.toString();
  } catch (_) {
    return null;
  }
}

Future<void> writeUserPref(String key, String value) async {
  final Map<String, dynamic> map = {};
  final raw = await impl.readUserPrefsJson();
  if (raw != null && raw.trim().isNotEmpty) {
    try {
      map.addAll(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {}
  }
  map[key] = value;
  await impl.writeUserPrefsJson(jsonEncode(map));
}
