import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/api/cloud_graphql_client.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';

class StoreProfileState {
  final String ownerName;
  final String ownerEmail;
  final String ownerPhone;
  final String storeName;
  final String storeTagline;
  final String businessAddress;
  final String currencySymbol;

  const StoreProfileState({
    this.ownerName = '',
    this.ownerEmail = '',
    this.ownerPhone = '',
    this.storeName = '',
    this.storeTagline = '',
    this.businessAddress = '',
    this.currencySymbol = '\$',
  });

  bool get hasCustomStoreName =>
      storeName.trim().isNotEmpty &&
      storeName.trim() != 'QuickStock Flagship Store';

  bool get hasCustomTagline =>
      storeTagline.trim().isNotEmpty &&
      storeTagline.trim() != 'Verified Merchant • Fast Local Delivery';

  bool get hasBusinessAddress => businessAddress.trim().isNotEmpty;

  StoreProfileState copyWith({
    String? ownerName,
    String? ownerEmail,
    String? ownerPhone,
    String? storeName,
    String? storeTagline,
    String? businessAddress,
    String? currencySymbol,
  }) {
    return StoreProfileState(
      ownerName: ownerName ?? this.ownerName,
      ownerEmail: ownerEmail ?? this.ownerEmail,
      ownerPhone: ownerPhone ?? this.ownerPhone,
      storeName: storeName ?? this.storeName,
      storeTagline: storeTagline ?? this.storeTagline,
      businessAddress: businessAddress ?? this.businessAddress,
      currencySymbol: currencySymbol ?? this.currencySymbol,
    );
  }
}

class StoreProfileNotifier extends Notifier<StoreProfileState> {
  static StoreProfileState _persistedCache = const StoreProfileState();
  static bool _hasSyncedCloud = false;

  @override
  StoreProfileState build() {
    if (!_hasSyncedCloud) {
      _hasSyncedCloud = true;
      Future.microtask(syncStoreProfileFromCloud);
    }
    return _persistedCache;
  }

  void updateProfile({
    String? ownerName,
    String? ownerEmail,
    String? ownerPhone,
    String? storeName,
    String? storeTagline,
    String? businessAddress,
    String? currencySymbol,
  }) {
    _persistedCache = state.copyWith(
      ownerName:
          (ownerName != null && ownerName.trim().isNotEmpty)
              ? ownerName.trim()
              : state.ownerName,
      ownerEmail:
          (ownerEmail != null && ownerEmail.trim().isNotEmpty)
              ? ownerEmail.trim()
              : state.ownerEmail,
      ownerPhone: ownerPhone != null ? ownerPhone.trim() : state.ownerPhone,
      storeName:
          (storeName != null && storeName.trim().isNotEmpty)
              ? storeName.trim()
              : state.storeName,
      storeTagline:
          storeTagline != null ? storeTagline.trim() : state.storeTagline,
      businessAddress:
          (businessAddress != null && businessAddress.trim().isNotEmpty)
              ? businessAddress.trim()
              : state.businessAddress,
      currencySymbol: currencySymbol ?? state.currencySymbol,
    );
    state = _persistedCache;
  }

  /// Syncs profile fields from AWS Cognito user attributes on sign-in.
  Future<void> syncFromCognito({String? fallbackEmail}) async {
    if (fallbackEmail != null && fallbackEmail.trim().isNotEmpty) {
      updateProfile(ownerEmail: fallbackEmail.trim());
    }
    try {
      final attributes =
          await ref.read(authRepositoryProvider).fetchUserAttributes();
      String? cognitoName;
      String? cognitoEmail = fallbackEmail;
      String? cognitoAddress;
      String? cognitoStoreName;
      String? cognitoPhone;

      for (final entry in attributes.entries) {
        final key = entry.key.toLowerCase();
        final val = entry.value.trim();
        if (val.isEmpty) continue;

        if (key == 'name') {
          cognitoName = val;
        } else if (key == 'email') {
          cognitoEmail = val;
        } else if (key == 'address') {
          cognitoAddress = val;
        } else if (key == 'phone_number') {
          cognitoPhone = val;
        } else if (key == 'custom:store_name') {
          cognitoStoreName = val;
        } else if (key == 'nickname' && cognitoStoreName == null) {
          cognitoStoreName = val;
        }
      }

      updateProfile(
        ownerName: cognitoName,
        ownerEmail: cognitoEmail,
        ownerPhone: cognitoPhone,
        storeName: cognitoStoreName,
        businessAddress: cognitoAddress,
      );
    } catch (_) {
      // Ignore if offline or attributes unavailable
    }

    await syncStoreProfileFromCloud();
  }

  /// Fetches the shared [StoreProfile] record from AppSync so Web and Mobile
  /// display the same store name, tagline, address, and contact info.
  Future<void> syncStoreProfileFromCloud() async {
    if (!Amplify.isConfigured) return;
    try {
      const query = '''
        query ListStoreProfiles {
          listStoreProfiles {
            items {
              id
              ownerEmail
              ownerName
              ownerPhone
              storeName
              storeTagline
              businessAddress
              currencySymbol
            }
          }
        }
      ''';
      final data = await CloudGraphQLClient.query(document: query);
      if (data == null) return;
      final items =
          data['listStoreProfiles']?['items'] as List<dynamic>? ?? const [];
      if (items.isEmpty) return;

      final match = items.cast<Map<String, dynamic>>().firstWhere(
            (e) => e['id'] == 'store_default',
            orElse: () => items.first as Map<String, dynamic>,
          );

      updateProfile(
        ownerName: match['ownerName'] as String?,
        ownerEmail: match['ownerEmail'] as String?,
        ownerPhone: match['ownerPhone'] as String?,
        storeName: match['storeName'] as String?,
        storeTagline: match['storeTagline'] as String?,
        businessAddress: match['businessAddress'] as String?,
        currencySymbol: match['currencySymbol'] as String?,
      );
    } catch (e) {
      safePrint('Error syncing store profile from cloud: $e');
    }
  }

  /// Pushes updated profile fields to AWS Cognito and AppSync when signed in.
  Future<void> pushToCognito() async {
    try {
      final attrs = <String, String>{
        if (state.ownerName.isNotEmpty) 'name': state.ownerName,
        if (state.businessAddress.isNotEmpty) 'address': state.businessAddress,
        if (state.storeName.isNotEmpty) 'nickname': state.storeName,
      };
      if (attrs.isNotEmpty) {
        await ref.read(authRepositoryProvider).updateUserAttributes(attrs);
      }
    } catch (_) {
      // Non-fatal if Cognito schema restricts certain standard attributes
    }

    await _pushStoreProfileToCloud();
  }

  Future<void> _pushStoreProfileToCloud() async {
    if (state.ownerEmail.trim().isEmpty) return;
    try {
      final input = <String, dynamic>{
        'id': 'store_default',
        'ownerEmail': state.ownerEmail,
        if (state.ownerName.isNotEmpty) 'ownerName': state.ownerName,
        if (state.ownerPhone.isNotEmpty) 'ownerPhone': state.ownerPhone,
        if (state.storeName.isNotEmpty) 'storeName': state.storeName,
        if (state.storeTagline.isNotEmpty) 'storeTagline': state.storeTagline,
        if (state.businessAddress.isNotEmpty)
          'businessAddress': state.businessAddress,
        'currencySymbol': state.currencySymbol,
      };

      const updateMutation = '''
        mutation UpdateStoreProfile(\$input: UpdateStoreProfileInput!) {
          updateStoreProfile(input: \$input) {
            id
          }
        }
      ''';
      final updated = await CloudGraphQLClient.mutate(
        document: updateMutation,
        variables: {'input': input},
      );

      if (updated == null) {
        const createMutation = '''
          mutation CreateStoreProfile(\$input: CreateStoreProfileInput!) {
            createStoreProfile(input: \$input) {
              id
            }
          }
        ''';
        await CloudGraphQLClient.mutate(
          document: createMutation,
          variables: {'input': input},
        );
      }
    } catch (e) {
      safePrint('Error pushing store profile to cloud: $e');
    }
  }
}

final storeProfileProvider =
    NotifierProvider<StoreProfileNotifier, StoreProfileState>(
      StoreProfileNotifier.new,
    );
