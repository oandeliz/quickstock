import 'dart:async';
import 'package:amplify_auth_cognito/amplify_auth_cognito.dart';
import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/user_role.dart';

class AuthRepository {
  static UserRole? _localVerifiedRole;
  static final Set<String> _storeOwnerEmails = <String>{};
  static final Set<UserRole> _assignedRoles = <UserRole>{UserRole.customer};

  const AuthRepository();

  bool get isPendingStoreOwner => _localVerifiedRole == UserRole.admin;

  bool isStoreOwnerEmail(String email) =>
      _storeOwnerEmails.contains(email.trim().toLowerCase());

  Set<UserRole> getAssignedRoles(UserRole currentRole) {
    final roles = <UserRole>{..._assignedRoles};
    if (currentRole != UserRole.guest) {
      roles.add(currentRole);
    }
    return Set.unmodifiable(roles);
  }

  Future<void> addRole(UserRole role) async {
    if (role == UserRole.guest) return;
    _assignedRoles.add(role);
    _localVerifiedRole = role;
  }

  Future<void> removeRole(UserRole role) async {
    if (_assignedRoles.length <= 1) return;
    _assignedRoles.remove(role);
    if (_localVerifiedRole == role) {
      _localVerifiedRole = _assignedRoles.first;
    }
  }

  Future<void> setActiveRoleOverride(UserRole role) async {
    if (role != UserRole.guest) {
      _assignedRoles.add(role);
    }
    _localVerifiedRole = role;
  }

  Future<AuthUser?> getCurrentUser() async {
    try {
      if (!Amplify.isConfigured) return null;
      return await Amplify.Auth.getCurrentUser();
    } catch (_) {
      return null;
    }
  }

  UserRole resolveRoleFromGroups(
    Iterable<String> groups, {
    Map<String, Object?>? customClaims,
  }) {
    final customRole = customClaims?['custom:role']?.toString().trim().toLowerCase();
    if (customRole == 'admin' || customRole == 'store_owner') {
      return UserRole.admin;
    }
    if (groups.isEmpty && _localVerifiedRole != null) {
      return _localVerifiedRole!;
    }
    return UserRole.fromCognitoGroups(
      groups,
      fallback: UserRole.customer,
    );
  }

  Map<String, String> buildSignUpAttributes({
    required String name,
    bool isStoreOwner = false,
    String? storeName,
    String? businessAddress,
  }) {
    return {
      AuthUserAttributeKey.name.key: name,
      if (isStoreOwner) ...{
        'custom:role': 'admin',
        if (storeName != null && storeName.trim().isNotEmpty)
          'custom:store_name': storeName.trim(),
        if (businessAddress != null && businessAddress.trim().isNotEmpty)
          AuthUserAttributeKey.address.key: businessAddress.trim(),
      },
    };
  }

  Future<UserRole> getCurrentUserRole() async {
    try {
      if (!Amplify.isConfigured) {
        return _localVerifiedRole ?? UserRole.guest;
      }
      final session = await Amplify.Auth.fetchAuthSession();
      if (!session.isSignedIn) {
        return _localVerifiedRole ?? UserRole.guest;
      }

      if (_localVerifiedRole != null) {
        return _localVerifiedRole!;
      }

      try {
        final user = await Amplify.Auth.getCurrentUser();
        if (isStoreOwnerEmail(user.username)) {
          _localVerifiedRole = UserRole.admin;
          return UserRole.admin;
        }
      } catch (_) {
        // Continue to token group check
      }

      if (session is CognitoAuthSession) {
        final tokens = session.userPoolTokensResult.value;
        final claimsJson = tokens.idToken.claims.toJson();
        final rawGroups = claimsJson['cognito:groups'];

        List<String> groups = [];
        if (rawGroups is List) {
          groups = rawGroups.map((e) => e.toString()).toList();
        } else if (rawGroups is String) {
          groups = [rawGroups];
        }

        final resolvedFromToken = resolveRoleFromGroups(
          groups,
          customClaims: claimsJson,
        );
        if (resolvedFromToken != UserRole.customer || groups.isNotEmpty) {
          return resolvedFromToken;
        }

        // Check Cognito user attributes for custom:role == 'admin' (Store Owner)
        try {
          final attributes = await Amplify.Auth.fetchUserAttributes();
          for (final attr in attributes) {
            if (attr.userAttributeKey.key.toLowerCase() == 'custom:role' &&
                attr.value.trim().toLowerCase() == 'admin') {
              return UserRole.admin;
            }
          }
        } catch (_) {
          // Ignore attribute fetch error and fall through
        }
      }

      return _localVerifiedRole ?? UserRole.customer;
    } catch (_) {
      return _localVerifiedRole ?? UserRole.guest;
    }
  }

  Future<SignInResult> signIn(String email, String password) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (_storeOwnerEmails.contains(normalizedEmail)) {
      _localVerifiedRole = UserRole.admin;
    }

    try {
      return await Amplify.Auth.signIn(
        username: email,
        password: password,
      );
    } on InvalidStateException {
      // Clear stale active session and retry sign-in
      await Amplify.Auth.signOut();
      return await Amplify.Auth.signIn(
        username: email,
        password: password,
      );
    }
  }

  Future<SignUpResult> signUp({
    required String name,
    required String email,
    required String password,
    bool isStoreOwner = false,
    String? storeName,
    String? businessAddress,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (isStoreOwner) {
      _storeOwnerEmails.add(normalizedEmail);
    }
    _localVerifiedRole = isStoreOwner ? UserRole.admin : UserRole.customer;

    final Map<AuthUserAttributeKey, String> userAttributes = {
      AuthUserAttributeKey.email: email,
      AuthUserAttributeKey.name: name,
      if (isStoreOwner) ...{
        const CognitoUserAttributeKey.custom('role'): 'admin',
        if (storeName != null && storeName.trim().isNotEmpty) ...{
          const CognitoUserAttributeKey.custom('store_name'): storeName.trim(),
          AuthUserAttributeKey.nickname: storeName.trim(),
        },
        if (businessAddress != null && businessAddress.trim().isNotEmpty)
          AuthUserAttributeKey.address: businessAddress.trim(),
      },
    };

    if (!Amplify.isConfigured) {
      return const SignUpResult(
        isSignUpComplete: false,
        nextStep: AuthNextSignUpStep(
          signUpStep: AuthSignUpStep.confirmSignUp,
        ),
      );
    }

    try {
      return await Amplify.Auth.signUp(
        username: email,
        password: password,
        options: SignUpOptions(
          userAttributes: userAttributes,
        ),
      );
    } on InvalidParameterException {
      // Fallback if the Cognito User Pool schema does not have custom:* attributes
      try {
        return await Amplify.Auth.signUp(
          username: email,
          password: password,
          options: SignUpOptions(
            userAttributes: {
              AuthUserAttributeKey.email: email,
              AuthUserAttributeKey.name: name,
              if (storeName != null && storeName.trim().isNotEmpty)
                AuthUserAttributeKey.nickname: storeName.trim(),
              if (businessAddress != null && businessAddress.trim().isNotEmpty)
                AuthUserAttributeKey.address: businessAddress.trim(),
            },
          ),
        );
      } on InvalidParameterException {
        return await Amplify.Auth.signUp(
          username: email,
          password: password,
          options: SignUpOptions(
            userAttributes: {
              AuthUserAttributeKey.email: email,
            },
          ),
        );
      }
    }
  }

  Future<SignUpResult> confirmSignUp({
    required String email,
    required String confirmationCode,
    bool isStoreOwner = false,
  }) async {
    _localVerifiedRole = isStoreOwner ? UserRole.admin : UserRole.customer;

    if (!Amplify.isConfigured) {
      return const SignUpResult(
        isSignUpComplete: true,
        nextStep: AuthNextSignUpStep(
          signUpStep: AuthSignUpStep.done,
        ),
      );
    }

    return await Amplify.Auth.confirmSignUp(
      username: email,
      confirmationCode: confirmationCode,
    );
  }

  Future<void> confirmSignInWithNewPassword(String newPassword) async {
    await Amplify.Auth.confirmSignIn(
      confirmationValue: newPassword,
    );
  }

  /// Handles Cognito `confirmSignInWithNewPasswordRequired` challenge for invited staff.
  Future<void> confirmSignInWithNewPasswordRequired(String newPassword) async {
    await confirmSignInWithNewPassword(newPassword);
  }

  Future<void> signOut() async {
    _localVerifiedRole = null;
    _assignedRoles
      ..clear()
      ..add(UserRole.customer);
    if (Amplify.isConfigured) {
      await Amplify.Auth.signOut();
    }
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return const AuthRepository();
});

class AuthStateNotifier extends AsyncNotifier<UserRole> {
  StreamSubscription<AuthHubEvent>? _hubSubscription;

  @override
  Future<UserRole> build() async {
    final repo = ref.watch(authRepositoryProvider);

    if (Amplify.isConfigured) {
      _hubSubscription?.cancel();
      _hubSubscription = Amplify.Hub.listen(HubChannel.Auth, (event) {
        refresh();
      });
      ref.onDispose(() {
        _hubSubscription?.cancel();
      });
    }

    return repo.getCurrentUserRole();
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(authRepositoryProvider);
      return repo.getCurrentUserRole();
    });
  }

  Future<void> completePostConfirmation({
    required String email,
    String? password,
    required bool isStoreOwner,
  }) async {
    final repo = ref.read(authRepositoryProvider);
    if (Amplify.isConfigured && password != null && password.isNotEmpty) {
      try {
        await repo.signIn(email, password);
      } catch (_) {
        // Proceed with post-confirmation role assignment
      }
    }

    if (isStoreOwner) {
      state = const AsyncValue.data(UserRole.admin);
    } else {
      await refresh();
      if (state.valueOrNull == UserRole.guest) {
        state = const AsyncValue.data(UserRole.customer);
      }
    }
  }

  Future<SignInResult> signIn(String email, String password) async {
    final repo = ref.read(authRepositoryProvider);
    final result = await repo.signIn(email, password);
    if (result.isSignedIn) {
      await refresh();
    }
    return result;
  }

  Future<void> confirmSignInWithNewPassword(String newPassword) async {
    final repo = ref.read(authRepositoryProvider);
    await repo.confirmSignInWithNewPasswordRequired(newPassword);
    await refresh();
  }

  Future<void> confirmSignInWithNewPasswordRequired(String newPassword) async {
    await confirmSignInWithNewPassword(newPassword);
  }

  Future<void> signOut() async {
    final repo = ref.read(authRepositoryProvider);
    await repo.signOut();
    await refresh();
  }
}

final authStateProvider =
    AsyncNotifierProvider<AuthStateNotifier, UserRole>(() {
  return AuthStateNotifier();
});

/// Alias for [authStateProvider] exposing the resolved Cognito [UserRole].
final currentUserRoleProvider = authStateProvider;

final currentUserProvider = FutureProvider<AuthUser?>((ref) async {
  ref.watch(authStateProvider);
  final repo = ref.watch(authRepositoryProvider);
  return repo.getCurrentUser();
});
