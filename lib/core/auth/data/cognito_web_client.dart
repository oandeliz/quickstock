import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:amplify_auth_cognito/amplify_auth_cognito.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'role_storage.dart';

class CognitoWebTokens {
  const CognitoWebTokens({
    required this.idToken,
    required this.accessToken,
    required this.refreshToken,
    required this.claims,
  });

  final String idToken;
  final String accessToken;
  final String? refreshToken;
  final Map<String, dynamic> claims;

  bool get isExpired {
    final exp = claims['exp'];
    if (exp is! num) return false;
    final expiresAt = DateTime.fromMillisecondsSinceEpoch(exp.toInt() * 1000);
    return DateTime.now().isAfter(
      expiresAt.subtract(const Duration(seconds: 60)),
    );
  }

  Map<String, dynamic> toJson() => {
        'idToken': idToken,
        'accessToken': accessToken,
        if (refreshToken != null) 'refreshToken': refreshToken,
      };
}

class CognitoWebAuthException implements Exception {
  const CognitoWebAuthException(this.type, this.message);

  final String type;
  final String message;

  @override
  String toString() => '$type: $message';
}

/// Pure-Dart Cognito client for Flutter Web (`USER_SRP_AUTH`, `GetUser`,
/// `UpdateUserAttributes`, `REFRESH_TOKEN_AUTH`) with `localStorage`
/// persistence so Web auth never depends on `worker_bee` Web Workers.
class CognitoWebClient {
  CognitoWebClient({
    required this.region,
    required this.userPoolId,
    required this.clientId,
  });

  static const String _storageKey = 'cognito_web_tokens';

  final String region;
  final String userPoolId;
  final String clientId;

  String? _pendingChallengeSession;
  String? _pendingChallengeUsername;
  CognitoWebTokens? _tokens;
  bool _hasRestored = false;

  CognitoWebTokens? get currentTokens => _tokens;
  bool get isSignedIn => _tokens != null;

  Future<void> restoreSession() async {
    if (_hasRestored) return;
    _hasRestored = true;
    final raw = await readUserPref(_storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final idToken = decoded['idToken'] as String?;
      final accessToken = decoded['accessToken'] as String?;
      final refreshToken = decoded['refreshToken'] as String?;
      if (idToken == null || accessToken == null) return;
      final tokens = CognitoWebTokens(
        idToken: idToken,
        accessToken: accessToken,
        refreshToken: refreshToken,
        claims: _decodeJwtClaims(idToken),
      );
      _tokens = tokens;
      if (tokens.isExpired && refreshToken != null) {
        await refreshSession();
      }
    } catch (_) {
      _tokens = null;
    }
  }

  Future<void> refreshSession() async {
    final refreshToken = _tokens?.refreshToken;
    if (refreshToken == null || refreshToken.isEmpty) {
      await signOut();
      return;
    }
    try {
      final resp = await _post('InitiateAuth', {
        'AuthFlow': 'REFRESH_TOKEN_AUTH',
        'ClientId': clientId,
        'AuthParameters': {
          'REFRESH_TOKEN': refreshToken,
        },
      });
      final authResult = resp['AuthenticationResult'] as Map<String, dynamic>?;
      if (authResult != null) {
        final idToken = authResult['IdToken'] as String;
        final accessToken = authResult['AccessToken'] as String;
        _tokens = CognitoWebTokens(
          idToken: idToken,
          accessToken: accessToken,
          refreshToken:
              (authResult['RefreshToken'] as String?) ?? refreshToken,
          claims: _decodeJwtClaims(idToken),
        );
        await _persistTokens();
      }
    } catch (_) {
      await signOut();
    }
  }

  Future<String?> getValidIdToken() async {
    await restoreSession();
    if (_tokens == null) return null;
    if (_tokens!.isExpired) {
      await refreshSession();
    }
    return _tokens?.idToken;
  }

  Future<String?> getValidAccessToken() async {
    await restoreSession();
    if (_tokens == null) return null;
    if (_tokens!.isExpired) {
      await refreshSession();
    }
    return _tokens?.accessToken;
  }

  Future<void> _persistTokens() async {
    if (_tokens == null) {
      await writeUserPref(_storageKey, '');
    } else {
      await writeUserPref(_storageKey, jsonEncode(_tokens!.toJson()));
    }
  }

  Future<void> signOut() async {
    _tokens = null;
    _pendingChallengeSession = null;
    _pendingChallengeUsername = null;
    _hasRestored = true;
    await writeUserPref(_storageKey, '');
  }

  static final BigInt _n = BigInt.parse(
    'FFFFFFFFFFFFFFFFC90FDAA22168C234C4C6628B80DC1CD1'
    '29024E088A67CC74020BBEA63B139B22514A08798E3404DD'
    'EF9519B3CD3A431B302B0A6DF25F14374FE1356D6D51C245'
    'E485B576625E7EC6F44C42E9A637ED6B0BFF5CB6F406B7ED'
    'EE386BFB5A899FA5AE9F24117C4B1FE649286651ECE45B3D'
    'C2007CB8A163BF0598DA48361C55D39A69163FA8FD24CF5F'
    '83655D23DCA3AD961C62F356208552BB9ED529077096966D'
    '670C354E4ABC9804F1746C08CA18217C32905E462E36CE3B'
    'E39E772C180E86039B2783A2EC07A28FB5C55DF06F4C52C9'
    'DE2BCBF6955817183995497CEA956AE515D2261898FA0510'
    '15728E5A8AAAC42DAD33170D04507A33A85521ABDF1CBA64'
    'ECFB850458DBEF0A8AEA71575D060C7DB3970F85A6E1E4C7'
    'ABF5AE8CDB0933D71E8C94E04A25619DCEE3D2261AD2EE6B'
    'F12FFA06D98A0864D87602733EC86A64521F2B18177B200C'
    'BBE117577A615D6C770988C0BAD946E208E24FA074E5AB31'
    '43DB5BFCE0FD108E4B82D120A93AD2CAFFFFFFFFFFFFFFFF',
    radix: 16,
  );
  static final BigInt _g = BigInt.from(2);

  String get _poolName {
    final idx = userPoolId.indexOf('_');
    return idx >= 0 ? userPoolId.substring(idx + 1) : userPoolId;
  }

  Uri get _endpoint => Uri.parse('https://cognito-idp.$region.amazonaws.com/');

  Future<Map<String, dynamic>> _post(
    String target,
    Map<String, dynamic> body,
  ) async {
    final response = await http.post(
      _endpoint,
      headers: {
        'Content-Type': 'application/x-amz-json-1.1',
        'X-Amz-Target': 'AWSCognitoIdentityProviderService.$target',
      },
      body: jsonEncode(body),
    );
    final decoded = response.body.trim().isEmpty
        ? <String, dynamic>{}
        : jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      final rawType = (decoded['__type'] as String? ?? 'AuthException')
          .split('#')
          .last;
      final message = decoded['message'] as String? ?? 'Authentication failed';
      throw CognitoWebAuthException(rawType, message);
    }
    return decoded;
  }

  Future<SignInResult> signIn(String email, String password) async {
    final a = _randomBigInt(128) % _n;
    final bigA = _g.modPow(a, _n);

    final initResp = await _post('InitiateAuth', {
      'AuthFlow': 'USER_SRP_AUTH',
      'ClientId': clientId,
      'AuthParameters': {
        'USERNAME': email,
        'SRP_A': bigA.toRadixString(16),
      },
    });

    final challengeName = initResp['ChallengeName'] as String?;
    if (challengeName != 'PASSWORD_VERIFIER') {
      return _handleChallengeOrResult(initResp);
    }

    final params = initResp['ChallengeParameters'] as Map<String, dynamic>;
    final userIdForSrp = params['USER_ID_FOR_SRP'] as String;
    final username = (params['USERNAME'] as String?) ?? userIdForSrp;
    final srpB = BigInt.parse(params['SRP_B'] as String, radix: 16);
    final salt = BigInt.parse(params['SALT'] as String, radix: 16);
    final secretBlock = params['SECRET_BLOCK'] as String;

    final k = _bytesToBigInt(
      sha256.convert([
        ..._padHex(_n),
        ..._padHex(_g),
      ]).bytes,
    );
    final u = _bytesToBigInt(
      sha256.convert([
        ..._padHex(bigA),
        ..._padHex(srpB),
      ]).bytes,
    );

    final userPassHash = sha256
        .convert(utf8.encode('$_poolName$userIdForSrp:$password'))
        .bytes;
    final x = _bytesToBigInt(
      sha256.convert([
        ..._padHex(salt),
        ...userPassHash,
      ]).bytes,
    );

    final gx = _g.modPow(x, _n);
    var base = (srpB - (k * gx)) % _n;
    if (base.isNegative) base += _n;
    final exp = a + (u * x);
    final s = base.modPow(exp, _n);

    final hkdfKey = _computeHkdf(
      ikm: _padHex(s),
      salt: _padHex(u),
      info: utf8.encode('Caldera Derived Key'),
    );

    final timestamp = _formatCognitoTimestamp(DateTime.now().toUtc());
    final msg = <int>[
      ...utf8.encode(_poolName),
      ...utf8.encode(userIdForSrp),
      ...base64Decode(secretBlock),
      ...utf8.encode(timestamp),
    ];
    final signature = base64Encode(
      Hmac(sha256, hkdfKey).convert(msg).bytes,
    );

    final challengeResp = await _post('RespondToAuthChallenge', {
      'ChallengeName': 'PASSWORD_VERIFIER',
      'ClientId': clientId,
      'ChallengeResponses': {
        'USERNAME': username,
        'PASSWORD_CLAIM_SECRET_BLOCK': secretBlock,
        'PASSWORD_CLAIM_SIGNATURE': signature,
        'TIMESTAMP': timestamp,
      },
    });

    return _handleChallengeOrResult(challengeResp, fallbackUsername: username);
  }

  Future<SignInResult> confirmNewPassword(String newPassword) async {
    final session = _pendingChallengeSession;
    final username = _pendingChallengeUsername;
    if (session == null || username == null) {
      throw const CognitoWebAuthException(
        'InvalidStateException',
        'No pending new-password challenge.',
      );
    }

    final resp = await _post('RespondToAuthChallenge', {
      'ChallengeName': 'NEW_PASSWORD_REQUIRED',
      'ClientId': clientId,
      'Session': session,
      'ChallengeResponses': {
        'USERNAME': username,
        'NEW_PASSWORD': newPassword,
      },
    });

    return _handleChallengeOrResult(resp, fallbackUsername: username);
  }

  Future<Map<String, String>> getUserAttributes() async {
    final accessToken = await getValidAccessToken();
    if (accessToken == null) return const {};
    final resp = await _post('GetUser', {
      'AccessToken': accessToken,
    });
    final list = resp['UserAttributes'] as List<dynamic>? ?? const [];
    final result = <String, String>{};
    for (final raw in list) {
      final item = raw as Map<String, dynamic>;
      final name = item['Name'] as String?;
      final value = item['Value'] as String?;
      if (name != null && value != null) {
        result[name] = value;
      }
    }
    return result;
  }

  Future<void> updateUserAttributes(Map<String, String> attributes) async {
    if (attributes.isEmpty) return;
    final accessToken = await getValidAccessToken();
    if (accessToken == null) return;
    await _post('UpdateUserAttributes', {
      'AccessToken': accessToken,
      'UserAttributes': [
        for (final entry in attributes.entries)
          {'Name': entry.key, 'Value': entry.value},
      ],
    });
  }

  Future<SignInResult> _handleChallengeOrResult(
    Map<String, dynamic> resp, {
    String? fallbackUsername,
  }) async {
    final authResult = resp['AuthenticationResult'] as Map<String, dynamic>?;
    if (authResult != null) {
      final idToken = authResult['IdToken'] as String;
      final accessToken = authResult['AccessToken'] as String;
      final refreshToken = authResult['RefreshToken'] as String?;
      _tokens = CognitoWebTokens(
        idToken: idToken,
        accessToken: accessToken,
        refreshToken: refreshToken,
        claims: _decodeJwtClaims(idToken),
      );
      _pendingChallengeSession = null;
      _pendingChallengeUsername = null;
      _hasRestored = true;
      await _persistTokens();
      return const SignInResult(
        isSignedIn: true,
        nextStep: AuthNextSignInStep(signInStep: AuthSignInStep.done),
      );
    }

    final challenge = resp['ChallengeName'] as String?;
    if (challenge == 'NEW_PASSWORD_REQUIRED') {
      _pendingChallengeSession = resp['Session'] as String?;
      final params = resp['ChallengeParameters'] as Map<String, dynamic>?;
      _pendingChallengeUsername =
          (params?['USER_ID_FOR_SRP'] as String?) ??
              (params?['USERNAME'] as String?) ??
              fallbackUsername;
      return const SignInResult(
        isSignedIn: false,
        nextStep: AuthNextSignInStep(
          signInStep: AuthSignInStep.confirmSignInWithNewPassword,
        ),
      );
    }

    return const SignInResult(
      isSignedIn: false,
      nextStep: AuthNextSignInStep(signInStep: AuthSignInStep.done),
    );
  }

  static Map<String, dynamic> _decodeJwtClaims(String jwt) {
    final parts = jwt.split('.');
    if (parts.length != 3) return const {};
    final normalized = base64Url.normalize(parts[1]);
    final jsonStr = utf8.decode(base64Url.decode(normalized));
    return jsonDecode(jsonStr) as Map<String, dynamic>;
  }

  static BigInt _randomBigInt(int byteLength) {
    final rng = Random.secure();
    final bytes = List<int>.generate(byteLength, (_) => rng.nextInt(256));
    return _bytesToBigInt(bytes);
  }

  static BigInt _bytesToBigInt(List<int> bytes) {
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return BigInt.parse(hex.isEmpty ? '0' : hex, radix: 16);
  }

  static List<int> _padHex(BigInt value) {
    var hex = value.toRadixString(16);
    if (hex.length.isOdd) {
      hex = '0$hex';
    } else if (hex.isNotEmpty && int.parse(hex[0], radix: 16) >= 8) {
      hex = '00$hex';
    }
    final out = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = int.parse(hex.substring(i * 2, i * 2 + 2), radix: 16);
    }
    return out;
  }

  static List<int> _computeHkdf({
    required List<int> ikm,
    required List<int> salt,
    required List<int> info,
  }) {
    final prk = Hmac(sha256, salt).convert(ikm).bytes;
    final t1 = Hmac(sha256, prk).convert([...info, 1]).bytes;
    return t1.sublist(0, 16);
  }

  static String _formatCognitoTimestamp(DateTime dt) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final wd = weekdays[dt.weekday - 1];
    final mo = months[dt.month - 1];
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    final ss = dt.second.toString().padLeft(2, '0');
    return '$wd $mo ${dt.day} $hh:$mm:$ss UTC ${dt.year}';
  }
}
