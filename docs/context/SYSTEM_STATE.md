# QuickStock System State Handoff

## 1. Stack Overview
- **Framework**: Flutter 3.x (Dart SDK `^3.11.5`, Material 3 UI, multi-platform Web + Mobile).
- **State Management**: `flutter_riverpod` (`^2.5.1`) & `riverpod_annotation` (`^2.3.5`) with reactive `AsyncNotifier`, `StreamNotifier`, and `Notifier` providers.
- **Local Persistence (Offline-First)**:
  - `drift` (`^2.20.0`, resolved to `2.28.2`) & `drift_flutter` (`^0.2.7`) with `sqlite3` (`^2.4.4`, resolved to `2.9.4`) on native platforms and Wasm/IndexedDB on Flutter Web.
  - Platform-adaptive connection loader in `lib/core/database/connection/` (`connection.dart`, `native.dart`, `web.dart`, `unsupported.dart`).
- **Cloud Backend & AI (AWS Amplify Gen 2)**:
  - **Authentication**: AWS Cognito (`amplify_auth_cognito: ^2.11.0`) with User Pool Groups (`Admins`, `Managers`, `Workers`, `Drivers`, `Customers`) and JWT claim role resolution.
  - **Database / API**: AWS AppSync / DynamoDB (`amplify_api: ^2.11.0`) for cloud synchronization with local Drift tables (`ProductsTable`, `OrdersTable`).
  - **AI / ML**: Amazon Bedrock integration planned for intelligent restock forecasting and visual catalog search.
- **Hardware / Utilities**:
  - `mobile_scanner` (`^7.4.2`) for barcode and delivery QR code scanning.
  - `qr_flutter` (`^4.1.0`) for generating customer order verification QR codes (`QS-XXXXXX`).

---

## 2. Project Progress & Branch Status
- **Active Branch**: `feature/day-6-cognito-auth-roles`
- **Days 1–5 Status (Completed)**:
  - **Days 1–2**: Offline-first Drift database (`AppDatabase`) with `ProductsTable` and `OrdersTable`, cloud sync repository (`InventoryRepositoryImpl`), and reactive Riverpod inventory & order notifiers.
  - **Days 3–4**: Delivery verification QR code generation (`DeliveryQrView`) and driver camera scanner verification (`DeliveryScannerView`).
  - **Day 5**: Complete multi-role UI dashboards and developer navigation harness:
    - Customer Storefront & Cart Checkout (`CustomerStorefrontScreen`, `CartCheckoutSheet`)
    - Delivery Driver Dashboard (`DriverDashboardScreen`)
    - Warehouse Operations Dashboard (`WarehouseFloorScreen`: Active Inventory, Restock Approvals, Outbound Packing)
    - Admin Executive Dashboard (`AdminDashboardScreen`: Business Metrics, Catalog Management, Team Management)
    - Developer Role Switcher Shell (`DevRoleShell`)
- **Day 6 Status (Completed on `feature/day-6-cognito-auth-roles`)**:
  - **Prompt 1**: Cognito `UserRole` enum, `AuthRepository` JWT `cognito:groups` resolver, and reactive `AuthStateNotifier` listening to `Amplify.Hub` (`HubChannel.Auth`).
  - **Prompt 2**: Root `AuthGatekeeper` routing shell with `kDebugMode` `DevRoleShell` toggle, plus unified `LoginScreen` (Customer Sign-In vs. Staff Portal with temporary password challenge modal).
  - **Prompt 3**: `CustomerRegisterScreen`, 6-digit OTP `EmailConfirmationScreen`, and Admin `TeamInvitationService` for staff invitation dispatch.

---

## 3. Known Fixes & Web Stability Resolutions
1. **Drift WebAssembly MIME Type & ABI Resolution (`lib/core/database/connection/web.dart` & `web/sqlite3.wasm`)**:
   - **Symptom 1**: Local web dev servers that omit `Content-Type: application/wasm` or return HTML 404 responses caused `WebAssembly.instantiateStreaming` inside `drift_worker.js` to fail with `"TypeError: Failed to execute 'compile' on 'WebAssembly': Incorrect response MIME type. Expected 'application/wasm'"`.
   - **Symptom 2**: A mismatched `sqlite3.wasm` binary (built for `sqlite3` 3.x expecting `dart.xFileControl`) failed instantiation against `sqlite3 2.9.4`, falling back to `WebDatabase` (`sql.js`) and throwing `UnsupportedError: Could not access the sql.js javascript library`.
   - **Resolution**:
     - Replaced `web/sqlite3.wasm` with the exact `drift 2.28.2` / `sqlite3 2.9.4` compatible WASM binary.
     - Updated `connect()` in `lib/core/database/connection/web.dart` to fetch `sqlite3.wasm` as a `Uint8List`, validate its 4-byte WASM magic header (`\0asm` = `0x00 0x61 0x73 0x6d`), and instantiate via `WasmSqlite3.load(bytes)` (which wraps the buffer in a synthetic `Response` with `'content-type': 'application/wasm'`).
     - Mounts `IndexedDbFileSystem.open(dbName: 'quickstock_db')` for persistent browser storage, with tiered fallbacks to `InMemoryFileSystem()` (`WasmDatabase.inMemory`), `DriftWebStorage.indexedDbIfSupported`, and in-memory `WebDatabase`.
2. **Riverpod Stream Error Guard (`lib/features/inventory/presentation/providers/inventory_notifier.dart`)**:
   - Updated `filteredProducts` and `lowStockProducts` to read `ref.watch(inventoryNotifierProvider).valueOrNull ?? []` instead of `.value ?? []` so loading or error states never synchronously throw inside widget `build()` methods.
3. **Warehouse SKU Substring Guard & Demo Catalog Seeding (`lib/features/warehouse/presentation/screens/warehouse_floor_screen.dart` & `lib/core/database/app_database.dart`)**:
   - Guarded SKU display against product IDs shorter than 8 characters (`item.id.length > 8 ? item.id.substring(0, 8) : item.id`).
   - Added automatic initial catalog and order seeding in `AppDatabase.migration.beforeOpen` when the local database is empty (disabled in `AppDatabase.forTesting`).
