import 'dart:convert';

import 'package:amplify_flutter/amplify_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:quickstock/amplify_outputs.dart';
import 'package:quickstock/core/auth/data/auth_repository.dart';

/// Executes AppSync GraphQL queries and mutations on both Mobile (via
/// `Amplify.API`) and Web (using the Cognito `IdToken` directly when signed in
/// via `CognitoWebClient`, or `Amplify.API` `AWS_IAM` for public reads).
class CloudGraphQLClient {
  CloudGraphQLClient._();

  static final Uri? _appSyncEndpoint = _parseEndpoint();

  static Uri? _parseEndpoint() {
    try {
      final decoded = jsonDecode(amplifyConfig) as Map<String, dynamic>;
      final data = decoded['data'] as Map<String, dynamic>?;
      final url = data?['url'] as String?;
      if (url != null && url.isNotEmpty) {
        return Uri.parse(url);
      }
    } catch (_) {}
    return null;
  }

  static Future<Map<String, dynamic>?> query({
    required String document,
    Map<String, dynamic> variables = const {},
    bool requireUserPools = false,
  }) async {
    if (!Amplify.isConfigured) return null;

    if (kIsWeb) {
      final idToken = await AuthRepository.getWebIdToken();
      if (idToken != null && idToken.isNotEmpty) {
        return _postWithToken(
          idToken: idToken,
          document: document,
          variables: variables,
        );
      }
      if (requireUserPools) return null;
    }

    final response = await Amplify.API
        .query(
          request: GraphQLRequest<String>(
            document: document,
            variables: variables,
            authorizationMode:
                requireUserPools ? APIAuthorizationType.userPools : null,
          ),
        )
        .response;
    if (response.hasErrors || response.data == null) {
      if (response.hasErrors) {
        safePrint('AppSync query errors: ${jsonEncode(response.errors)}');
      }
      return null;
    }
    return jsonDecode(response.data!) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>?> mutate({
    required String document,
    Map<String, dynamic> variables = const {},
  }) async {
    if (!Amplify.isConfigured) return null;

    if (kIsWeb) {
      final idToken = await AuthRepository.getWebIdToken();
      if (idToken == null || idToken.isEmpty) {
        safePrint('Skipping AppSync mutation on Web: not signed in.');
        return null;
      }
      return _postWithToken(
        idToken: idToken,
        document: document,
        variables: variables,
      );
    }

    final response = await Amplify.API
        .mutate(
          request: GraphQLRequest<String>(
            document: document,
            variables: variables,
            authorizationMode: APIAuthorizationType.userPools,
          ),
        )
        .response;
    if (response.hasErrors || response.data == null) {
      if (response.hasErrors) {
        safePrint('AppSync mutation errors: ${jsonEncode(response.errors)}');
      }
      return null;
    }
    return jsonDecode(response.data!) as Map<String, dynamic>;
  }

  static Future<Map<String, dynamic>?> _postWithToken({
    required String idToken,
    required String document,
    required Map<String, dynamic> variables,
  }) async {
    final endpoint = _appSyncEndpoint;
    if (endpoint == null) return null;

    final res = await http.post(
      endpoint,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': idToken,
      },
      body: jsonEncode({
        'query': document,
        if (variables.isNotEmpty) 'variables': variables,
      }),
    );

    if (res.statusCode != 200) {
      safePrint('AppSync HTTP ${res.statusCode}: ${res.body}');
      return null;
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    if (decoded['errors'] != null) {
      safePrint('AppSync GraphQL errors: ${jsonEncode(decoded['errors'])}');
      return null;
    }
    return decoded['data'] as Map<String, dynamic>?;
  }
}
