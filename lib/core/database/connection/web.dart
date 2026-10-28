import 'dart:js_interop';

import 'package:drift/drift.dart';
import 'package:drift/wasm.dart';
// ignore: deprecated_member_use
import 'package:drift/web.dart';
import 'package:flutter/foundation.dart';
import 'package:sqlite3/wasm.dart';

@JS('fetch')
external JSPromise<_JsResponse> _fetch(JSString url);

extension type _JsResponse._(JSObject _) implements JSObject {
  external bool get ok;
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

DatabaseConnection connect() {
  return DatabaseConnection.delayed(Future.sync(() async {
    try {
      final response = await _fetch('sqlite3.wasm'.toJS).toDart;
      if (!response.ok) {
        throw StateError('Failed to fetch sqlite3.wasm');
      }

      final buffer = await response.arrayBuffer().toDart;
      final bytes = buffer.toDart.asUint8List();

      // Verify WebAssembly binary magic header (\0asm = 0x00, 0x61, 0x73, 0x6d)
      // before invoking WebAssembly compilation so missing/HTML responses never
      // trigger a browser MIME type compile error.
      if (bytes.length < 4 ||
          bytes[0] != 0x00 ||
          bytes[1] != 0x61 ||
          bytes[2] != 0x73 ||
          bytes[3] != 0x6d) {
        throw StateError(
          'Invalid sqlite3.wasm binary header (non-wasm response)',
        );
      }

      // WasmSqlite3.load(Uint8List) constructs a synthetic Response with
      // 'content-type': 'application/wasm', avoiding Chrome MIME type failures
      // when local dev servers omit or misconfigure wasm headers.
      final sqlite3 = await WasmSqlite3.load(bytes);

      try {
        final fs = await IndexedDbFileSystem.open(dbName: 'quickstock_db');
        sqlite3.registerVirtualFileSystem(fs, makeDefault: true);
        return DatabaseConnection(
          WasmDatabase(
            sqlite3: sqlite3,
            path: '/quickstock_db.sqlite',
            fileSystem: fs,
          ),
        );
      } catch (idbError) {
        debugPrint(
          'IndexedDbFileSystem unavailable ($idbError). Using in-memory WasmDatabase.',
        );
        sqlite3.registerVirtualFileSystem(
          InMemoryFileSystem(),
          makeDefault: true,
        );
        return DatabaseConnection(WasmDatabase.inMemory(sqlite3));
      }
    } catch (e) {
      debugPrint(
        'WasmDatabase initialization failed ($e). Falling back to WebDatabase / IndexedDB.',
      );
      try {
        final storage =
            await DriftWebStorage.indexedDbIfSupported('quickstock_db');
        return DatabaseConnection(WebDatabase.withStorage(storage));
      } catch (fallbackError) {
        debugPrint(
          'WebDatabase fallback failed ($fallbackError). Using in-memory WebDatabase.',
        );
        return DatabaseConnection(WebDatabase('quickstock_db'));
      }
    }
  }));
}
