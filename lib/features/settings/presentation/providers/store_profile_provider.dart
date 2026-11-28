import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  @override
  StoreProfileState build() => _persistedCache;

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
    if (!Amplify.isConfigured) return;

    try {
      final attributes = await Amplify.Auth.fetchUserAttributes();
      String? cognitoName;
      String? cognitoEmail = fallbackEmail;
      String? cognitoAddress;
      String? cognitoStoreName;
      String? cognitoPhone;

      for (final attr in attributes) {
        final key = attr.userAttributeKey.key.toLowerCase();
        final val = attr.value.trim();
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
  }

  /// Pushes updated profile fields to AWS Cognito when signed in.
  Future<void> pushToCognito() async {
    if (!Amplify.isConfigured) return;
    try {
      final attrs = <AuthUserAttribute>[
        if (state.ownerName.isNotEmpty)
          AuthUserAttribute(
            userAttributeKey: AuthUserAttributeKey.name,
            value: state.ownerName,
          ),
        if (state.businessAddress.isNotEmpty)
          AuthUserAttribute(
            userAttributeKey: AuthUserAttributeKey.address,
            value: state.businessAddress,
          ),
        if (state.storeName.isNotEmpty)
          AuthUserAttribute(
            userAttributeKey: AuthUserAttributeKey.nickname,
            value: state.storeName,
          ),
      ];
      if (attrs.isNotEmpty) {
        await Amplify.Auth.updateUserAttributes(attributes: attrs);
      }
    } catch (_) {
      // Non-fatal if Cognito schema restricts certain standard attributes
    }
  }
}

final storeProfileProvider =
    NotifierProvider<StoreProfileNotifier, StoreProfileState>(
      StoreProfileNotifier.new,
    );
