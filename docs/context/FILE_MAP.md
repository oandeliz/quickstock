# QuickStock Core File Map

## Root Entrypoints
- `lib/main.dart`: Application bootstrap, Amplify initialization (`AmplifyAuthCognito`, `AmplifyAPI`), `ProviderScope` wrapper, and root `AuthGatekeeper` mount.
- `lib/amplify_outputs.dart`: AWS Amplify Gen 2 configuration outputs.

---

## `lib/core/` — Core Infrastructure

### Authentication (`lib/core/auth/`)
- `lib/core/auth/domain/user_role.dart`: `UserRole` enum (`admin`, `manager`, `worker`, `driver`, `customer`, `guest`) with role-check getters (`isStaff`, `canManageInventory`, `isDriver`, `isCustomer`).
- `lib/core/auth/data/auth_repository.dart`: `AuthRepository` (Cognito session inspection, `cognito:groups` JWT claim extraction, `signIn`, `confirmSignInWithNewPassword`, `signOut`) and Riverpod providers (`authRepositoryProvider`, `authStateProvider`, `currentUserProvider`).
- `lib/core/auth/presentation/auth_gatekeeper.dart`: Reactive root widget (`AuthGatekeeper`) that routes users to their role-specific dashboard and provides a `kDebugMode` toggle for `DevRoleShell`.

### Local Database (`lib/core/database/`)
- `lib/core/database/app_database.dart`: Drift `@DriftDatabase` definition (`AppDatabase`) managing `Products` and `Orders`, schema migrations, and initial catalog seeding.
- `lib/core/database/app_database.g.dart`: Generated Drift database implementation.
- `lib/core/database/tables/products_table.dart`: Drift `Products` table schema (`id`, `sku`, `title`, `description`, `price`, `stockCount`, `lowStockThreshold`, `updatedAt`, `isSynced`).
- `lib/core/database/tables/orders_table.dart`: Drift `Orders` table schema (`id`, `customerName`, `customerAddress`, `status`, `totalAmount`, `createdAt`, `qrToken`, `isSynced`).
- `lib/core/database/connection/connection.dart`: Conditional export selecting `native.dart`, `web.dart`, or `unsupported.dart`.
- `lib/core/database/connection/native.dart`: Native SQLite database connection using `driftDatabase` / `sqlite3_flutter_libs`.
- `lib/core/database/connection/web.dart`: Flutter Web database connection attempting `WasmDatabase.open` with automatic fallback to `DriftWebStorage.indexedDbIfSupported` (`WebDatabase`).
- `lib/core/database/connection/unsupported.dart`: Fallback stub throwing `UnsupportedError` on unsupported platforms.

### Core Providers (`lib/core/providers/`)
- `lib/core/providers/database_provider.dart`: Riverpod provider exposing the singleton `AppDatabase` instance (`appDatabaseProvider`).
- `lib/core/providers/database_provider.g.dart`: Generated Riverpod code for `database_provider.dart`.

---

## `lib/features/` — Feature Modules

### Auth (`lib/features/auth/`)
- `lib/features/auth/presentation/screens/login_screen.dart`: Unified `LoginScreen` featuring a `SegmentedButton` for **Customer Sign In** vs. **Staff Portal**, temporary password challenge modal (`AuthSignInStep.confirmSignInWithNewPassword`), registration link, and **Continue as Guest** action.
- `lib/features/auth/presentation/screens/customer_register_screen.dart`: `CustomerRegisterScreen` for customer self-registration via `Amplify.Auth.signUp` with name, email, and password validation.
- `lib/features/auth/presentation/screens/email_confirmation_screen.dart`: `EmailConfirmationScreen` for 6-digit OTP verification (`Amplify.Auth.confirmSignUp`), code resend (`Amplify.Auth.resendSignUpCode`), and automatic sign-in upon verification.

### Customer (`lib/features/customer/`)
- `lib/features/customer/presentation/screens/customer_storefront_screen.dart`: Customer-facing product catalog storefront with search, stock badges, guest/authenticated user banner, sign-in/sign-out actions, and cart drawer trigger.
- `lib/features/customer/presentation/widgets/cart_checkout_sheet.dart`: Modal bottom sheet for reviewing cart items, entering delivery address, placing orders, and displaying the generated order QR code.
- `lib/features/customer/presentation/providers/cart_provider.dart`: Riverpod state management for customer shopping cart items, quantities, and total calculation.
- `lib/features/customer/presentation/providers/cart_provider.g.dart`: Generated Riverpod provider code for the shopping cart.

### Delivery (`lib/features/delivery/`)
- `lib/features/delivery/presentation/screens/driver_dashboard_screen.dart`: Delivery driver portal showing active/completed dispatches, customer address details, manual dispatch completion, and camera QR scan launch.
- `lib/features/delivery/presentation/widgets/delivery_scanner_view.dart`: `mobile_scanner` camera view verifying customer order QR tokens to mark deliveries complete.
- `lib/features/delivery/presentation/providers/delivery_notifier.dart`: Riverpod notifier filtering pending/delivered orders and handling QR token verification.
- `lib/features/delivery/presentation/providers/delivery_notifier.g.dart`: Generated Riverpod provider code for delivery operations.

### Warehouse (`lib/features/warehouse/`)
- `lib/features/warehouse/presentation/screens/warehouse_floor_screen.dart`: Warehouse worker interface for real-time stock counts, quick `+1` / `-1` / `+10` stock adjustments, and low-stock filtering.

### Admin (`lib/features/admin/`)
- `lib/features/admin/presentation/screens/admin_dashboard_screen.dart`: Executive dashboard for Admins and Managers with real-time valuation metrics, SKU counts, low-stock alerts, Add Product modal, and Team Management invitation modal.
- `lib/features/admin/data/team_invitation_service.dart`: `TeamInvitationService` and `TeamMembersNotifier` (`teamMembersProvider`) handling staff invitation dispatch (`Managers`, `Workers`, `Drivers`) and `Pending Invite` status tracking.

### Navigation (`lib/features/navigation/`)
- `lib/features/navigation/presentation/screens/dev_role_shell.dart`: Developer harness allowing instant switching across Customer, Driver, Warehouse, and Admin views during development and testing.

### Shared Domain Features (`lib/features/inventory/` & `lib/features/orders/`)
- `lib/features/inventory/domain/inventory_repository.dart`: Abstract repository contract for product inventory operations.
- `lib/features/inventory/data/inventory_repository_impl.dart`: Drift-backed implementation of `InventoryRepository`.
- `lib/features/inventory/presentation/providers/inventory_notifier.dart`: Reactive Riverpod notifier for product catalog CRUD, stock adjustments, and `lowStockProductsProvider`.
- `lib/features/inventory/presentation/providers/inventory_notifier.g.dart`: Generated Riverpod code for inventory state.
- `lib/features/orders/presentation/providers/order_notifier.dart`: Reactive Riverpod notifier managing order creation and delivery status updates.
- `lib/features/orders/presentation/providers/order_notifier.g.dart`: Generated Riverpod code for orders state.
- `lib/features/orders/presentation/widgets/delivery_qr_view.dart`: Widget rendering the `qr_flutter` verification code for a placed order.

