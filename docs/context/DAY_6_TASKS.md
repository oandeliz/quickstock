# Day 6 Tasks & Full Specifications (`feature/day-6-cognito-auth-roles`)

This document contains the full specifications for the 3 Day 6 prompts implementing AWS Cognito Group Resolution, the `AuthGatekeeper` Routing Shell & Login Portal, and Customer/Staff Onboarding.

---

## Prompt 1: Cognito Group Resolution & Reactive Auth State

### Goal
Implement the domain role model, AWS Cognito JWT group claim parser, and reactive Riverpod authentication state notifier.

### Specifications
1. **Domain Model (`lib/core/auth/domain/user_role.dart`)**:
   - Create `enum UserRole { admin, manager, worker, driver, customer, guest }`.
   - Provide role capability getters:
     - `bool get isStaff` -> `admin`, `manager`, `worker`, or `driver`.
     - `bool get canManageInventory` -> `admin` or `manager`.
     - `bool get isDriver` -> `driver`.
     - `bool get isCustomer` -> `customer` or `guest`.
2. **Auth Repository (`lib/core/auth/data/auth_repository.dart`)**:
   - `getCurrentUser()`: Calls `Amplify.Auth.getCurrentUser()` when `Amplify.isConfigured` is `true`; returns `null` on exception or when unconfigured.
   - `getCurrentUserRole()`:
     - Fetches session via `Amplify.Auth.fetchAuthSession()`.
     - Returns `UserRole.guest` if `!Amplify.isConfigured` or `!session.isSignedIn`.
     - Inspects `CognitoAuthSession.userPoolTokensResult.value.idToken.claims.toJson()['cognito:groups']`.
     - Maps Cognito User Pool Groups to `UserRole`:
       - `Admins` / `admin` -> `UserRole.admin`
       - `Managers` / `manager` -> `UserRole.manager`
       - `Workers` / `worker` -> `UserRole.worker`
       - `Drivers` / `driver` -> `UserRole.driver`
       - `Customers` / `customer` -> `UserRole.customer`
     - Defaults to `UserRole.customer` for signed-in users without an explicit group, and `UserRole.guest` on error.
   - Authentication methods:
     - `signIn(String email, String password)` -> `Amplify.Auth.signIn(username: email, password: password)`
     - `confirmSignInWithNewPassword(String newPassword)` -> `Amplify.Auth.confirmSignIn(confirmationValue: newPassword)`
     - `signOut()` -> `Amplify.Auth.signOut()`
3. **Riverpod State Management (`lib/core/auth/data/auth_repository.dart`)**:
   - `authRepositoryProvider`: `Provider<AuthRepository>`.
   - `authStateProvider`: `AsyncNotifierProvider<AuthStateNotifier, UserRole>` that listens to `Amplify.Hub.listen(HubChannel.Auth, ...)` and automatically refreshes the active `UserRole` on auth events.
   - `currentUserProvider`: `FutureProvider<AuthUser?>` watching `authStateProvider`.

---

## Prompt 2: `AuthGatekeeper` Root Router & Unified `LoginScreen`

### Goal
Route users reactively to their role-specific workspace via `AuthGatekeeper` (while preserving a `kDebugMode` developer role switcher) and provide a unified `LoginScreen` supporting both customer sign-in and staff temporary-password onboarding.

### Specifications
1. **Root Gatekeeper (`lib/core/auth/presentation/auth_gatekeeper.dart`)**:
   - Observe `ref.watch(authStateProvider)`.
   - **Loading**: Render branded splash screen (`'Resolving user authentication session...'`).
   - **Error**: Render error view with a `'Retry Session'` action (`ref.refresh(authStateProvider)`).
   - **Data (`UserRole`)**:
     - `UserRole.guest` | `UserRole.customer` -> `CustomerStorefrontScreen`
     - `UserRole.driver` -> `DriverDashboardScreen`
     - `UserRole.worker` -> `WarehouseFloorScreen`
     - `UserRole.admin` | `UserRole.manager` -> `AdminDashboardScreen`
   - **Debug Mode Escape Hatch (`kDebugMode`)**:
     - Display a floating `'Dev Shell (<role>)'` button in the bottom-right corner that switches to `DevRoleShell`, with an `'Exit Dev Shell'` pill in the top-right corner to return to live Cognito role routing.
2. **Unified Login Screen (`lib/features/auth/presentation/screens/login_screen.dart`)**:
   - **Portal Selector**: `SegmentedButton<LoginPortalType>` toggling between **Customer Sign In** (`LoginPortalType.customer`) and **Staff Portal** (`LoginPortalType.staff`).
   - **Staff Portal Guidance**: Display an informational banner when **Staff Portal** is active instructing Managers, Drivers, and Warehouse staff to use the temporary password sent to their work email.
   - **Force-Change Password Challenge (`AuthSignInStep.confirmSignInWithNewPassword`)**:
     - If `signIn()` returns `AuthSignInStep.confirmSignInWithNewPassword`, open a non-dismissible `'Set New Password'` dialog, validate the new permanent password (minimum 8 characters), call `confirmSignInWithNewPassword()`, and refresh `authStateProvider`.
   - **Navigation**:
     - Show `'Don't have an account? Create Customer Account'` in Customer mode to push `CustomerRegisterScreen`.
     - Provide a `'Continue as Guest'` button to pop back to the storefront.

---

## Prompt 3: Customer Self-Registration, Email OTP Verification & Admin Staff Invites

### Goal
Implement customer self-service registration with 6-digit email OTP verification, and wire the Admin Dashboard's team invitation workflow to dispatch staff invites mapped to Cognito User Pool Groups.

### Specifications
1. **Customer Registration (`lib/features/auth/presentation/screens/customer_register_screen.dart`)**:
   - Collect Full Name, Email Address, Password (min 8 chars), and Confirm Password.
   - Call `Amplify.Auth.signUp(username: email, password: password, options: SignUpOptions(userAttributes: {AuthUserAttributeKey.name: name}))`.
   - If `!res.isSignUpComplete`, push `EmailConfirmationScreen(email: email, password: password)`.
2. **Email OTP Verification (`lib/features/auth/presentation/screens/email_confirmation_screen.dart`)**:
   - Accept 6-digit numeric OTP code (`FilteringTextInputFormatter.digitsOnly`).
   - Call `Amplify.Auth.confirmSignUp(username: email, confirmationCode: code)`.
   - On completion (`res.isSignUpComplete`), auto-sign in using `authRepo.signIn(email, password)`, refresh `authStateProvider`, and pop back to the root screen (`Navigator.of(context).popUntil((route) => route.isFirst)`).
   - Provide a `'Didn't receive code? Resend'` button calling `Amplify.Auth.resendSignUpCode(username: email)`.
3. **Admin Staff Invitation Service & UI (`lib/features/admin/data/team_invitation_service.dart` & `lib/features/admin/presentation/screens/admin_dashboard_screen.dart`)**:
   - `TeamInvitationService.inviteStaffMember({required String name, required String email, required String role})`:
     - Map selected role to Cognito User Pool Group:
       - `'Manager'` -> `'Managers'`
       - `'Warehouse Worker'` / `'Worker'` -> `'Workers'`
       - `'Driver'` -> `'Drivers'`
     - Return a `TeamMember` record with `status: TeamMemberStatus.pendingInvite`.
   - `TeamMembersNotifier` (`teamMembersProvider`):
     - Prepend newly invited staff members to the team list and render a `'Pending Invite'` badge in `AdminDashboardScreen`.
