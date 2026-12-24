import 'dart:js_interop';

bool get isFlutterTest => false;

const String _rolesStorageKey = 'quickstock_saved_roles';
const String _prefsStorageKey = 'quickstock_user_prefs';

@JS('window.localStorage')
external _LocalStorage get _localStorage;

extension type _LocalStorage._(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
}

Future<String?> readSavedRolesJson() async {
  try {
    return _localStorage.getItem(_rolesStorageKey.toJS)?.toDart;
  } catch (_) {
    return null;
  }
}

Future<void> writeSavedRolesJson(String json) async {
  try {
    _localStorage.setItem(_rolesStorageKey.toJS, json.toJS);
  } catch (_) {
    // Ignore storage quota or private browsing errors
  }
}

Future<String?> readUserPrefsJson() async {
  try {
    return _localStorage.getItem(_prefsStorageKey.toJS)?.toDart;
  } catch (_) {
    return null;
  }
}

Future<void> writeUserPrefsJson(String json) async {
  try {
    _localStorage.setItem(_prefsStorageKey.toJS, json.toJS);
  } catch (_) {
    // Ignore storage quota or private browsing errors
  }
}
