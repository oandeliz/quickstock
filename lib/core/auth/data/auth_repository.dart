import 'dart:async';
import 'dart:convert';
import 'package:amplify_auth_cognito/amplify_auth_cognito.dart';
import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/amplify_outputs.dart';

import '../domain/user_role.dart';
import 'cognito_web_client.dart';
import 'role_storage.dart';

class AuthRepository {
  static UserRole? _localVerifiedRole;
  static String? _activeUserKey;
  static bool _hasLoadedStorage = false;
  static final Set<String> _storeOwnerEmails = <String>{};
  static final Set<UserRole> _assignedRoles = <UserRole>{UserRole.customer};
  static final Map<String, ({Set<UserRole> roles, UserRole activeRole})>
      _savedRolesByUser = {};
  static final CognitoWebClient _webClient = _createWebClient();

  static CognitoWebClient _createWebClient() {
    try {
      final decoded = jsonDecode(amplifyConfig) as Map<String, dynamic>;
      final auth = decoded['auth'] as Map<String, dynamic>;
      return CognitoWebClient(
        region: auth['aws_region'] as String,
        userPoolId: auth['user_pool_id'] as String,
        clientId: auth['user_pool_client_id'] as String,
      );
    } catch (_) {
      return CognitoWebClient(
        region: 'us-east-1',
        userPoolId: 'us-east-1_s959Tc5CR',
        clientId: '3htsmot48b56p36lnvtvc7n1in',
      );
    }
  }

  static Future<String?> getWebIdToken() => _webClient.getValidIdToken();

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

  Future<void> _ensureLoadedFromStorage() async {
    if (_hasLoadedStorage) return;
    _hasLoadedStorage = true;
    final raw = await readSavedRolesJson();
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      for (final entry in decoded.entries) {
        final data = entry.value as Map<String, dynamic>;
        final roleNames = (data['roles'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList();
        final parsedRoles = <UserRole>{};
        for (final name in roleNames) {
          final match = UserRole.values.where((r) => r.name == name);
          if (match.isNotEmpty) parsedRoles.add(match.first);
        }
        if (parsedRoles.isEmpty) parsedRoles.add(UserRole.customer);

        final activeName = data['activeRole']?.toString();
        final activeMatch = UserRole.values.where((r) => r.name == activeName);
        final activeRole =
            activeMatch.isNotEmpty ? activeMatch.first : parsedRoles.first;

        _savedRolesByUser[entry.key] = (
          roles: parsedRoles,
          activeRole: activeRole,
        );
      }
    } catch (_) {
      // Ignore corrupted local role cache
    }
  }

  Future<String> _resolveActiveUserKey() async {
    if (_activeUserKey != null && _activeUserKey!.isNotEmpty) {
      return _activeUserKey!;
    }
    try {
      if (Amplify.isConfigured) {
        try {
          final attrs = await Amplify.Auth.fetchUserAttributes();
          for (final attr in attrs) {
            if (attr.userAttributeKey == AuthUserAttributeKey.email &&
                attr.value.trim().isNotEmpty) {
              _activeUserKey = attr.value.trim().toLowerCase();
              return _activeUserKey!;
            }
          }
        } catch (_) {}
        final user = await Amplify.Auth.getCurrentUser();
        if (user.username.trim().isNotEmpty) {
          _activeUserKey = user.username.trim().toLowerCase();
          return _activeUserKey!;
        }
      }
    } catch (_) {}
    return 'local_user';
  }

  Future<void> _persistCurrentUserRoles() async {
    await _ensureLoadedFromStorage();
    final key = await _resolveActiveUserKey();
    final rolesCopy = Set<UserRole>.from(_assignedRoles);
    final active = _localVerifiedRole ??
        (rolesCopy.isNotEmpty ? rolesCopy.first : UserRole.customer);
    _savedRolesByUser[key] = (roles: rolesCopy, activeRole: active);

    final serialized = <String, dynamic>{
      for (final entry in _savedRolesByUser.entries)
        entry.key: {
          'roles': entry.value.roles.map((r) => r.name).toList(),
          'activeRole': entry.value.activeRole.name,
        },
    };
    await writeSavedRolesJson(jsonEncode(serialized));
  }

  Future<void> _restoreRolesForUser(String userKey) async {
    await _ensureLoadedFromStorage();
    final saved = _savedRolesByUser[userKey];
    if (saved == null) return;
    _assignedRoles
      ..clear()
      ..addAll(saved.roles);
    _localVerifiedRole = saved.activeRole;
  }

  @visibleForTesting
  Future<void> restoreRolesForTesting(String email) async {
    final normalized = email.trim().toLowerCase();
    _activeUserKey = normalized;
    await _restoreRolesForUser(normalized);
  }

  Future<void> addRole(UserRole role) async {
    if (role == UserRole.guest) return;
    _assignedRoles.add(role);
    _localVerifiedRole = role;
    await _persistCurrentUserRoles();
    await _syncRoleAttributeToCognito(role);
  }

  Future<void> removeRole(UserRole role) async {
    if (_assignedRoles.length <= 1) return;
    _assignedRoles.remove(role);
    if (_localVerifiedRole == role) {
      _localVerifiedRole = _assignedRoles.first;
    }
    await _persistCurrentUserRoles();
  }

  Future<void> setActiveRoleOverride(UserRole role) async {
    if (role != UserRole.guest) {
      _assignedRoles.add(role);
    }
    _localVerifiedRole = role;
    await _persistCurrentUserRoles();
    if (role != UserRole.guest) {
      await _syncRoleAttributeToCognito(role);
    }
  }

  Future<void> _syncRoleAttributeToCognito(UserRole role) async {
    try {
      await updateUserAttributes({'custom:role': role.name});
    } catch (_) {
      // Non-fatal if offline or custom:role is not yet in User Pool schema
    }
  }

  Future<AuthUser?> getCurrentUser() async {
    if (kIsWeb) {
      await _webClient.restoreSession();
      if (_webClient.isSignedIn) {
        final claims = _webClient.currentTokens!.claims;
        final sub = claims['sub']?.toString() ?? 'web_user';
        final email =
            claims['email']?.toString() ?? _activeUserKey ?? 'web_user';
        return AuthUser(
          userId: sub,
          username: email,
          signInDetails: CognitoSignInDetailsApiBased(username: email),
        );
      }
      return null;
    }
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
    if (customRole != null && customRole.isNotEmpty) {
      final matched = UserRole.values.where((r) => r.name == customRole);
      if (matched.isNotEmpty) {
        return matched.first;
      }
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

  Future<Map<String, String>> fetchUserAttributes() async {
    if (kIsWeb) {
      await _webClient.restoreSession();
      if (!_webClient.isSignedIn) return const {};
      try {
        return await _webClient.getUserAttributes();
      } catch (_) {
        final claims = _webClient.currentTokens?.claims ?? const {};
        return {
          for (final entry in claims.entries)
            if (entry.value != null) entry.key: entry.value.toString(),
        };
      }
    }
    if (!Amplify.isConfigured) return const {};
    final attrs = await Amplify.Auth.fetchUserAttributes();
    return {
      for (final attr in attrs) attr.userAttributeKey.key: attr.value,
    };
  }

  Future<void> updateUserAttributes(Map<String, String> attributes) async {
    if (attributes.isEmpty) return;
    if (kIsWeb) {
      await _webClient.restoreSession();
      if (!_webClient.isSignedIn) return;
      await _webClient.updateUserAttributes(attributes);
      return;
    }
    if (!Amplify.isConfigured) return;
    final list = [
      for (final entry in attributes.entries)
        AuthUserAttribute(
          userAttributeKey: _resolveAttributeKey(entry.key),
          value: entry.value,
        ),
    ];
    await Amplify.Auth.updateUserAttributes(attributes: list);
  }

  static AuthUserAttributeKey _resolveAttributeKey(String key) {
    return switch (key.toLowerCase()) {
      'name' => AuthUserAttributeKey.name,
      'email' => AuthUserAttributeKey.email,
      'address' => AuthUserAttributeKey.address,
      'nickname' => AuthUserAttributeKey.nickname,
      'phone_number' => AuthUserAttributeKey.phoneNumber,
      _ => CognitoUserAttributeKey.custom(
          key.startsWith('custom:') ? key.substring(7) : key,
        ),
    };
  }

  Future<UserRole> getCurrentUserRole() async {
    if (kIsWeb) {
      await _webClient.restoreSession();
      if (_webClient.isSignedIn) {
        final claims = _webClient.currentTokens!.claims;
        final email = claims['email']?.toString().trim().toLowerCase();
        if (email != null && email.isNotEmpty && _activeUserKey == null) {
          _activeUserKey = email;
          await _restoreRolesForUser(email);
        }
        if (_localVerifiedRole != null) {
          return _localVerifiedRole!;
        }
        final rawGroups = claims['cognito:groups'];
        final groups = rawGroups is List
            ? rawGroups.map((e) => e.toString()).toList()
            : (rawGroups is String ? [rawGroups] : <String>[]);
        final resolved = resolveRoleFromGroups(groups, customClaims: claims);
        if (resolved != UserRole.customer || groups.isNotEmpty) {
          _assignedRoles.add(resolved);
          _localVerifiedRole = resolved;
          return resolved;
        }
        try {
          final attrs = await fetchUserAttributes();
          final attrRole = attrs['custom:role']?.trim().toLowerCase();
          if (attrRole != null && attrRole.isNotEmpty) {
            final parsed = attrRole == 'store_owner'
                ? UserRole.admin
                : UserRole.values
                    .where((r) => r.name == attrRole)
                    .firstOrNull;
            if (parsed != null && parsed != UserRole.guest) {
              _assignedRoles.add(parsed);
              _localVerifiedRole = parsed;
              return parsed;
            }
          }
        } catch (_) {}
        return resolved;
      }
      return _localVerifiedRole ?? UserRole.guest;
    }
    try {
      if (!Amplify.isConfigured) {
        return _localVerifiedRole ?? UserRole.guest;
      }
      final session = await Amplify.Auth.fetchAuthSession();
      if (!session.isSignedIn) {
        return _localVerifiedRole ?? UserRole.guest;
      }

      if (_activeUserKey == null) {
        final userKey = await _resolveActiveUserKey();
        await _restoreRolesForUser(userKey);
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
    _activeUserKey = normalizedEmail;
    await _restoreRolesForUser(normalizedEmail);
    if (_storeOwnerEmails.contains(normalizedEmail)) {
      _assignedRoles.add(UserRole.admin);
      _localVerifiedRole = UserRole.admin;
    }

    if (kIsWeb) {
      return await _webClient.signIn(email, password);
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
    _activeUserKey = normalizedEmail;
    if (isStoreOwner) {
      _storeOwnerEmails.add(normalizedEmail);
      _assignedRoles.add(UserRole.admin);
    }
    _localVerifiedRole = isStoreOwner ? UserRole.admin : UserRole.customer;
    await _persistCurrentUserRoles();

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
    if (kIsWeb) {
      await _webClient.confirmNewPassword(newPassword);
      return;
    }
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
    _activeUserKey = null;
    _assignedRoles
      ..clear()
      ..add(UserRole.customer);
    if (kIsWeb) {
      await _webClient.signOut();
    } else if (Amplify.isConfigured) {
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
