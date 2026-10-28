# QuickStock File Map (`lib/core/` & `lib/features/`)

## Root Application Files
- `lib/main.dart`: App entrypoint initializing `ProviderScope`, `QuickStockPreviewApp`, and mounting `AuthGatekeeper` as `home`.
- `lib/amplify_outputs.dart`: AWS Amplify Gen 2 configuration payload (Cognito User Pool, Identity Pool, and AppSync GraphQL endpoint).

---

## `lib/core/` — Core Infrastructure, Auth & Database

### Authentication (`lib/core/auth/`)
- `lib/core/auth/domain/user_role.dart`:
  - `UserRole` enum (`admin`, `manager`, `worker`, `driver`, `customer`, `guest`).
  - Role capability getters: `isStaff`, `canManageInventory`, `isDriver`, `isCustomer`.
- `lib/core/auth/data/auth_repository.dart`:
  - `AuthRepository`: Inspects `Amplify.Auth.fetchAuthSession()`, extracts `cognito:groups` from `CognitoAuthSession.userPoolTokensResult.value.idToken.claims`, and exposes `getCurrentUser()`, `getCurrentUserRole()`, `signIn()`, `confirmSignInWithNewPassword()`, and `signOut()`.
  - Providers: `authRepositoryProvider`, `authStateProvider` (`AsyncNotifierProvider<AuthStateNotifier, UserRole>` listening to `HubChannel.Auth`), and `currentUserProvider` (`FutureProvider<AuthUser?>`).
- `lib/core/auth/presentation/auth_gatekeeper.dart`:
  - `AuthGatekeeper`: Root `ConsumerStatefulWidget` routing each resolved `UserRole` to its target screen (`CustomerStorefrontScreen`, `DriverDashboardScreen`, `WarehouseFloorScreen`, `AdminDashboardScreen`), with a `kDebugMode` floating toggle for `DevRoleShell`.

### Local Offline-First Database (`lib/core/database/`)
- `lib/core/database/app_database.dart`:
  - `AppDatabase`: Drift `@DriftDatabase(tables: [ProductsTable, OrdersTable])` with `watchAllProducts()`, `upsertProduct()`, `decrementStock()`, `watchPendingOrders()`, `watchCompletedOrders()`, `confirmDelivery()`, and automatic initial catalog/order seeding on first open.
- `lib/core/database/app_database.g.dart`: Generated Drift database classes (`ProductsTableData`, `ProductsTableCompanion`, `OrdersTableData`, `OrdersTableCompanion`).
- `lib/core/database/tables/products_table.dart`: `ProductsTable` schema (`id`, `title`, `description`, `price`, `stockCount`, `isSynced`, `lastUpdated`).
- `lib/core/database/tables/orders_table.dart`: `OrdersTable` schema (`id`, `customerId`, `status` [`OrderStatus`], `deliveryToken`, `totalAmount`, `isSynced`, `createdAt`).
- `lib/core/database/connection/connection.dart`: Conditional platform connection router (`web.dart` on JS interop, `native.dart` on `dart:io`, `unsupported.dart` fallback).
- `lib/core/database/connection/native.dart`: Native SQLite connection using `driftDatabase(name: 'quickstock_db')`.
- `lib/core/database/connection/web.dart`: Web database initializer using byte-verified `WasmSqlite3.load` + `IndexedDbFileSystem` (`quickstock_db`) with fallbacks to `InMemoryFileSystem`, `DriftWebStorage.indexedDbIfSupported`, and in-memory `WebDatabase`.
- `lib/core/database/connection/unsupported.dart`: Platform stub throwing `UnsupportedError`.

### Core Providers (`lib/core/providers/`)
- `lib/core/providers/database_provider.dart`: Keep-alive Riverpod provider `appDatabaseProvider` exposing the `AppDatabase` instance.
- `lib/core/providers/database_provider.g.dart`: Generated Riverpod provider code for `appDatabaseProvider`.

---

## `lib/features/` — Feature Screens, Widgets & Providers

### Authentication Screens (`lib/features/auth/`)
- `lib/features/auth/presentation/screens/login_screen.dart`:
  - `LoginScreen`: Unified login UI with `SegmentedButton<LoginPortalType>` switching between **Customer Sign In** and **Staff Portal**, temporary password challenge dialog (`AuthSignInStep.confirmSignInWithNewPassword`), customer registration link, and **Continue as Guest** action.
- `lib/features/auth/presentation/screens/customer_register_screen.dart`:
  - `CustomerRegisterScreen`: Self-registration form calling `Amplify.Auth.signUp` with `AuthUserAttributeKey.name` and routing to `EmailConfirmationScreen`.
- `lib/features/auth/presentation/screens/email_confirmation_screen.dart`:
  - `EmailConfirmationScreen`: 6-digit OTP verification screen calling `Amplify.Auth.confirmSignUp`, supporting code resend via `Amplify.Auth.resendSignUpCode`, and auto-signing in on completion.

### Customer Storefront & Cart (`lib/features/customer/`)
- `lib/features/customer/presentation/screens/customer_storefront_screen.dart`:
  - `CustomerStorefrontScreen`: Product catalog grid, live search bar, visual search bottom sheet trigger, Sign In / Register navigation, and cart badge.
- `lib/features/customer/presentation/widgets/cart_checkout_sheet.dart`:
  - `CartCheckoutSheet`: Bottom sheet displaying cart line items, total calculation, checkout confirmation, and order `DeliveryQrView` display.
- `lib/features/customer/presentation/providers/cart_provider.dart`:
  - `CartNotifier` (`cartNotifierProvider`) & `cartTotalProvider`: Manages cart items (`CartItem`), quantities, stock decrement, and order creation on checkout.
- `lib/features/customer/presentation/providers/cart_provider.g.dart`: Generated Riverpod code for `cartNotifierProvider` and `cartTotalProvider`.

### Delivery Driver Portal (`lib/features/delivery/`)
- `lib/features/delivery/presentation/screens/driver_dashboard_screen.dart`:
  - `DriverDashboardScreen`: Two-tab driver interface (**Active Stops** & **Completed Stops**) with offline mode banner and **Verify Drop-off** QR scanner launcher.
- `lib/features/delivery/presentation/widgets/delivery_scanner_view.dart`:
  - `DeliveryScannerView`: Camera barcode/QR scanner (`MobileScanner`) + manual fallback trigger verifying order `QS-XXXXXX` delivery tokens.
- `lib/features/delivery/presentation/providers/delivery_notifier.dart`:
  - `DeliveryNotifier` (`deliveryNotifierProvider`): Executes `verifyAndDeliver(orderId, scannedToken)` against `AppDatabase.confirmDelivery`.
- `lib/features/delivery/presentation/providers/delivery_notifier.g.dart`: Generated Riverpod code for `deliveryNotifierProvider`.

### Warehouse Operations (`lib/features/warehouse/`)
- `lib/features/warehouse/presentation/screens/warehouse_floor_screen.dart`:
  - `WarehouseFloorScreen`: Three-tab warehouse dashboard (**Active Inventory**, **Restock Approvals**, **Outbound Packing**) with instant `+1`/`-1` stock steppers, manual stock override modal with audit reasons, and `+50` restock approval actions.

### Admin & Team Management (`lib/features/admin/`)
- `lib/features/admin/presentation/screens/admin_dashboard_screen.dart`:
  - `AdminDashboardScreen`: Executive overview with 4 live KPI metric cards (Total Valuation, Active SKUs, Low Stock Items, Pending Deliveries), **Add New Product** modal bottom sheet, and **Invite Team Member** dialog.
- `lib/features/admin/data/team_invitation_service.dart`:
  - `TeamInvitationService` (`teamInvitationServiceProvider`) & `TeamMembersNotifier` (`teamMembersProvider`): Maps staff roles (`Manager`, `Warehouse Worker`, `Driver`) to Cognito User Pool Groups (`Managers`, `Workers`, `Drivers`) and tracks `TeamMemberStatus.active` vs. `TeamMemberStatus.pendingInvite`.

### Developer Navigation Shell (`lib/features/navigation/`)
- `lib/features/navigation/presentation/screens/dev_role_shell.dart`:
  - `DevRoleShell`: Bottom `NavigationBar` shell switching between Customer, Driver, Warehouse, and Admin screens for rapid multi-role testing.

### Shared Inventory & Orders State (`lib/features/inventory/` & `lib/features/orders/`)
- `lib/features/inventory/domain/inventory_repository.dart`: `InventoryRepository` interface (`watchProducts`, `syncProductsFromCloud`, `updateStock`).
- `lib/features/inventory/data/inventory_repository_impl.dart`: `InventoryRepositoryImpl` synchronizing Drift `ProductsTable` with AWS Amplify GraphQL API.
- `lib/features/inventory/presentation/providers/inventory_notifier.dart`:
  - Providers: `inventoryRepositoryProvider`, `inventoryNotifierProvider` (`InventoryNotifier`), `productSearchQueryProvider` (`ProductSearchQuery`), `filteredProductsProvider`, and `lowStockProductsProvider`.
- `lib/features/inventory/presentation/providers/inventory_notifier.g.dart`: Generated Riverpod code for inventory providers.
- `lib/features/orders/presentation/providers/order_notifier.dart`:
  - Providers: `orderNotifierProvider` (`OrderNotifier` watching pending/out-for-delivery orders and generating `QS-XXXXXX` tokens via `createOrder`) and `completedOrdersProvider`.
- `lib/features/orders/presentation/providers/order_notifier.g.dart`: Generated Riverpod code for order providers.
- `lib/features/orders/presentation/widgets/delivery_qr_view.dart`: `DeliveryQrView` widget rendering the customer's `QrImageView` and human-readable `QS-XXXXXX` token.
