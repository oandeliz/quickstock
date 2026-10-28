# QuickStock System State Handoff

## 1. Current Architecture & Tech Stack
- **Framework**: Flutter 3.x (Dart SDK `^3.11.5`, Material 3 UI, multi-platform Web + Mobile).
- **State Management**: `flutter_riverpod` (`^2.5.1`) & `riverpod_annotation` (`^2.3.5`) with reactive `AsyncNotifier` and `StreamNotifier` providers.
- **Local Persistence (Offline-First)**:
  - `drift` (`^2.20.0`) & `drift_flutter` (`^0.2.7`) with `sqlite3` (`^2.4.4`) on native platforms and Wasm/IndexedDB on Flutter Web.
  - Platform-adaptive connection loader in `lib/core/database/connection/` (`native.dart`, `web.dart`, `unsupported.dart`).
- **Cloud Backend & AI (AWS Amplify Gen 2)**:
  - **Authentication**: AWS Cognito (`amplify_auth_cognito: ^2.11.0`) with User Pool Groups (`Admins`, `Managers`, `Workers`, `Drivers`, `Customers`) and JWT claim role resolution.
  - **Database / API**: AWS AppSync / DynamoDB (`amplify_api: ^2.11.0`) for cloud sync with local Drift tables (`Products`, `Orders`).
  - **AI / ML**: Amazon Bedrock integration planned for intelligent restock forecasting and catalog insights.
- **Hardware / Utilities**:
  - `mobile_scanner` (`^7.4.2`) for barcode and delivery QR code scanning.
  - `qr_flutter` (`^4.1.0`) for generating customer order verification QR codes.

---

## 2. Project Progress & Git State
- **Active Branch**: `feature/day-6-cognito-auth-roles`
- **Days 1–5 (Completed)**:
  - **Day 1–2**: Offline-first Drift database (`AppDatabase`) with `Products` and `Orders` tables, seeding logic, and reactive Riverpod inventory & order notifiers.
  - **Day 3–4**: Delivery verification QR generation (`DeliveryQrView`) and driver scanner workflow (`DeliveryScannerView`).
  - **Day 5**: Multi-role UI dashboards completed across all personas:
    - Customer Storefront & Cart Checkout (`CustomerStorefrontScreen`, `CartCheckoutSheet`)
    - Delivery Driver Dashboard (`DriverDashboardScreen`)
    - Warehouse Floor Stock & Restock Interface (`WarehouseFloorScreen`)
    - Admin & Manager Executive Dashboard (`AdminDashboardScreen`)
    - Developer Role Switcher Shell (`DevRoleShell`)
- **Day 6 (Completed on `feature/day-6-cognito-auth-roles`)**:
  - Prompt 1: Cognito `UserRole` enum, `AuthRepository` JWT `cognito:groups` parser, and reactive `AuthStateNotifier` listening to `Amplify.Hub` (`HubChannel.Auth`).
  - Prompt 2: Root `AuthGatekeeper` routing shell with `kDebugMode` Dev Shell escape hatch, plus unified `LoginScreen` (Customer Sign-In vs. Staff Portal with temporary password challenge handling).
  - Prompt 3: `CustomerRegisterScreen`, 6-digit OTP `EmailConfirmationScreen`, and Admin `TeamInvitationService` for staff invitation dispatch.

---

## 3. Critical Bug & Resolution: Drift WebAssembly MIME Type Failure on Chrome
### Problem Symptom
When running QuickStock on Flutter Web (Chrome), `WasmDatabase.open` attempts to fetch and instantiate `sqlite3.wasm`. If `sqlite3.wasm` or `drift_worker.js` is missing from `web/` or served by the dev/hosting server with an incorrect MIME type (e.g., `text/html` or `application/octet-stream` instead of `application/wasm`), Chrome throws a `WebAssembly.compile` MIME type error and blocks database initialization.

### Implemented & Required Fallback (`lib/core/database/connection/web.dart`)
`connect()` resolves the WebAssembly MIME type crash inside `DatabaseConnection.delayed`:
1. **Primary (Byte-verified `WasmSqlite3.load` + `IndexedDbFileSystem`)**:
   - Fetches `sqlite3.wasm` as an `ArrayBuffer` (`Uint8List`) and validates the 4-byte WebAssembly magic header (`\0asm` = `0x00 0x61 0x73 0x6d`) before invoking WebAssembly compilation so non-WASM/HTML responses never trigger a browser compile error.
   - Calls `WasmSqlite3.load(bytes)`, which wraps the byte buffer in a synthetic `Response` with `'content-type': 'application/wasm'`, eliminating Chrome's `"TypeError: Failed to execute 'compile' on 'WebAssembly': Incorrect response MIME type. Expected 'application/wasm'"`.
   - Attaches `IndexedDbFileSystem.open(dbName: 'quickstock_db')` for persistent browser storage (or falls back to `InMemoryFileSystem()` + `WasmDatabase.inMemory(sqlite3)`).
2. **Tier-1 Fallback (`WebDatabase` + IndexedDB)**: On exception, catches the error and initializes `DriftWebStorage.indexedDbIfSupported('quickstock_db')` with `WebDatabase.withStorage(storage)`.
3. **Tier-2 Fallback (In-Memory `WebDatabase`)**: If IndexedDB is restricted, falls back to in-memory `WebDatabase('quickstock_db')`.

