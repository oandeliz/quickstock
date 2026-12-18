import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

const String _fileName = 'quickstock_saved_roles.json';

Future<File> _getRolesFile() async {
  final dir = await getApplicationSupportDirectory();
  return File(p.join(dir.path, _fileName));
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
