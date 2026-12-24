import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

bool get isFlutterTest => Platform.environment.containsKey('FLUTTER_TEST');

const String _fileName = 'quickstock_saved_roles.json';
const String _prefsFileName = 'quickstock_user_prefs.json';

Future<File> _getRolesFile([String name = _fileName]) async {
  final dir = await getApplicationSupportDirectory();
  return File(p.join(dir.path, name));
}

Future<String?> readSavedRolesJson() async {
  if (Platform.environment.containsKey('FLUTTER_TEST')) return null;
  try {
    final file = await _getRolesFile();
    if (await file.exists()) {
      return await file.readAsString();
    }
  } catch (_) {
    // Ignore in environments without path_provider (e.g. unit/widget tests)
  }
  return null;
}

Future<void> writeSavedRolesJson(String json) async {
  if (Platform.environment.containsKey('FLUTTER_TEST')) return;
  try {
    final file = await _getRolesFile();
    await file.writeAsString(json, flush: true);
  } catch (_) {
    // Ignore in environments without path_provider (e.g. unit/widget tests)
  }
}

Future<String?> readUserPrefsJson() async {
  if (Platform.environment.containsKey('FLUTTER_TEST')) return null;
  try {
    final file = await _getRolesFile(_prefsFileName);
    if (await file.exists()) {
      return await file.readAsString();
    }
  } catch (_) {
    // Ignore in environments without path_provider
  }
  return null;
}

Future<void> writeUserPrefsJson(String json) async {
  if (Platform.environment.containsKey('FLUTTER_TEST')) return;
  try {
    final file = await _getRolesFile(_prefsFileName);
    await file.writeAsString(json, flush: true);
  } catch (_) {
    // Ignore in environments without path_provider
  }
}
