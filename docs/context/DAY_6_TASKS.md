# Day 6 Tasks & Specifications (`feature/day-6-cognito-auth-roles`)

This document records the exact specifications for the three Day 6 prompts implementing AWS Cognito Authentication & Role-Based Access Control (RBAC) in QuickStock.

---

## Prompt 1: Cognito `UserRole` Resolver & Reactive Auth State

### Objective
Establish the domain model and repository layer to inspect AWS Cognito sessions, parse `cognito:groups` from the ID token claims, and expose a reactive Riverpod `AsyncNotifier<UserRole>` that updates automatically on Cognito Hub auth events.

### Specifications
1. **`UserRole` Enum (`lib/core/auth/domain/user_role.dart`)**:
   - Define roles: `admin`, `manager`, `worker`, `driver`, `customer`, `guest`.
   - Helper getters:
     - `isStaff`: `true` for `admin`, `manager`, `worker`, `driver`.
     - `canManageInventory`: `true` for `admin`, `manager`.
     - `isDriver`: `true` for `driver`.
     - `isCustomer`: `true` for `customer` or `guest`.
2. **`AuthRepository` (`lib/core/auth/data/auth_repository.dart`)**:
   - `getCurrentUser()`: Safely calls `Amplify.Auth.getCurrentUser()` when `Amplify.isConfigured` is true; returns `null` if unauthenticated or unconfigured.
   - `getCurrentUserRole()`:
     - Calls `Amplify.Auth.fetchAuthSession()`.
     - Returns `UserRole.guest` if `!Amplify.isConfigured` or `!session.isSignedIn`.
     - Casts session to `CognitoAuthSession`, extracts `userPoolTokensResult.value.idToken.claims.toJson()['cognito:groups']`.
     - Maps Cognito groups case-insensitively:
       - `Admins` / `admin` -> `UserRole.admin`
       - `Managers` / `manager` -> `UserRole.manager`
       - `Workers` / `worker` -> `UserRole.worker`
       - `Drivers` / `driver` -> `UserRole.driver`
       - `Customers` / `customer` -> `UserRole.customer`
     - Defaults to `UserRole.customer` for authenticated users without a staff group, and `UserRole.guest` on any error.
   - Auth actions:
     - `signIn(String email, String password)` via `Amplify.Auth.signIn`.
     - `confirmSignInWithNewPassword(String newPassword)` via `Amplify.Auth.confirmSignIn` (handles staff first-login temporary password challenge).
     - `signOut()` via `Amplify.Auth.signOut`.
3. **Riverpod Providers (`lib/core/auth/data/auth_repository.dart`)**:
   - `authRepositoryProvider`: Exposes `AuthRepository`.
   - `authStateProvider` (`AsyncNotifierProvider<AuthStateNotifier, UserRole>`):
     - Subscribes to `Amplify.Hub.listen(HubChannel.Auth, ...)` to trigger `refresh()` whenever sign-in, sign-out, or token refresh events fire.
     - Exposes `refresh()`, `signIn()`, `confirmSignInWithNewPassword()`, and `signOut()`.
   - `currentUserProvider` (`FutureProvider<AuthUser?>`): Watches `authStateProvider` and resolves the active `AuthUser`.

---

## Prompt 2: `AuthGatekeeper` Routing Shell & Unified `LoginScreen`

### Objective
Replace the static dev root screen with a reactive `AuthGatekeeper` widget that routes users to the appropriate role dashboard while preserving a `kDebugMode` developer shell toggle, and build a unified `LoginScreen` for both customers and invited staff.

### Specifications
1. **`AuthGatekeeper` (`lib/core/auth/presentation/auth_gatekeeper.dart`)**:
   - Watches `authStateProvider`.
   - **Loading state**: Displays QuickStock branding and `'Resolving user authentication session...'` progress indicator.
   - **Error state**: Displays error message with a `'Retry Session'` button (`ref.refresh(authStateProvider)`).
   - **Data state (`UserRole` routing)**:
     - `UserRole.guest` | `UserRole.customer` -> `CustomerStorefrontScreen`
     - `UserRole.driver` -> `DriverDashboardScreen`
     - `UserRole.worker` -> `WarehouseFloorScreen`
     - `UserRole.admin` | `UserRole.manager` -> `AdminDashboardScreen`
   - **Developer Escape Hatch (`kDebugMode`)**:
     - Renders a floating `'Dev Shell (<role>)'` pill in the bottom-right corner that switches to `DevRoleShell` for rapid multi-role UI testing, with an `'Exit Dev Shell'` pill to return to live Cognito role routing.
2. **Unified `LoginScreen` (`lib/features/auth/presentation/screens/login_screen.dart`)**:
   - **Portal Switcher**: `SegmentedButton<LoginPortalType>` toggling between **Customer Sign In** (`LoginPortalType.customer`) and **Staff Portal** (`LoginPortalType.staff`).
   - **Staff Portal Notice**: Displays an informational banner explaining that Managers, Drivers, and Warehouse staff should sign in using the temporary password sent to their work email.
   - **Temporary Password Challenge (`AuthSignInStep.confirmSignInWithNewPassword`)**:
     - When `signIn` returns `confirmSignInWithNewPassword`, automatically opens a non-dismissible `'Set New Password'` modal dialog (`_showNewPasswordDialog()`).
     - Calls `confirmSignInWithNewPassword`, refreshes `authStateProvider`, and navigates to the staff member's role dashboard.
   - **Navigation Actions**:
     - Customer mode displays `'Don't have an account? Create Customer Account'` pushing `CustomerRegisterScreen`.
     - Bottom `'Continue as Guest'` button pops back to `CustomerStorefrontScreen`.
3. **Storefront Auth Integration (`lib/features/customer/presentation/screens/customer_storefront_screen.dart`)**:
   - Displays guest vs. authenticated customer status and provides quick Sign In / Sign Out actions in the app bar.

---

## Prompt 3: Customer Self-Registration, Email OTP Verification & Admin Staff Invite

### Objective
Enable self-service customer account creation with 6-digit email OTP verification, and wire the Admin Dashboard's "Invite Team Member" modal to dispatch staff invitations with role-to-Cognito-group mapping.

### Specifications
1. **`CustomerRegisterScreen` (`lib/features/auth/presentation/screens/customer_register_screen.dart`)**:
   - Form fields: Full Name, Email Address, Password (min 8 chars), Confirm Password (must match).
   - Calls `Amplify.Auth.signUp` with `AuthUserAttributeKey.name`.
   - When `!res.isSignUpComplete`, navigates to `EmailConfirmationScreen(email: email, password: password)`.
2. **`EmailConfirmationScreen` (`lib/features/auth/presentation/screens/email_confirmation_screen.dart`)**:
   - Accepts 6-digit numeric OTP confirmation code (`FilteringTextInputFormatter.digitsOnly`).
   - Calls `Amplify.Auth.confirmSignUp(username: email, confirmationCode: code)`.
   - On completion (`res.isSignUpComplete`), automatically signs the user in with `authRepo.signIn(email, password)`, refreshes `authStateProvider`, and pops back to the root storefront (`Navigator.of(context).popUntil((route) => route.isFirst)`).
   - Includes a `'Didn't receive code? Resend'` button wired to `Amplify.Auth.resendSignUpCode`.
3. **Admin Staff Invitation (`lib/features/admin/data/team_invitation_service.dart` & `lib/features/admin/presentation/screens/admin_dashboard_screen.dart`)**:
   - `TeamInvitationService.inviteStaffMember({required String name, required String email, required String role})`:
     - Maps UI role selection to Cognito User Pool Groups:
       - `'Manager'` -> `'Managers'`
       - `'Warehouse Worker'` / `'Worker'` -> `'Workers'`
       - `'Driver'` -> `'Drivers'`
     - Dispatches the invitation and returns a new `TeamMember` with `status: TeamMemberStatus.pendingInvite`.
   - `TeamMembersNotifier` (`teamMembersProvider`):
     - Maintains the list of active and invited staff members.
     - `AdminDashboardScreen` renders each team member with role badge and a `'Pending Invite'` badge for newly invited staff.

