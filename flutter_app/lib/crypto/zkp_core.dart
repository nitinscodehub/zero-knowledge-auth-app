import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';

class ZKPSchnorr {
  static final BigInt P = BigInt.parse(
    '0xFFFFFFFFFFFFFFFFC90FDAA22168C234C4C6628B80DC1CD1',
  );
  static final BigInt Q = BigInt.parse(
    '0x7FFFFFFFFFFFFFFFF7FFFFFBE8000000000009E5D15D',
  );
  static final BigInt G = BigInt.from(5);

  static final SecureRandom _secureRandom = _initSecureRandom();

  static SecureRandom _initSecureRandom() {
    final secureRandom = FortunaRandom();
    final random = Random.secure();
    final seeds = List<int>.generate(32, (_) => random.nextInt(256));
    secureRandom.seed(KeyParameter(Uint8List.fromList(seeds)));
    return secureRandom;
  }

  static BigInt _randBelow(BigInt n) {
    BigInt result;
    do {
      final bytes = _secureRandom.nextBytes(32);
      result = BigInt.parse(
        '0x${bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join('')}',
      );
      result = result % n;
    } while (result == BigInt.zero);
    return result;
  }

  static BigInt generatePrivateKey() {
    return _randBelow(Q);
  }

  static BigInt derivePublicKey(BigInt privateKey) {
    return G.modPow(privateKey, P);
  }

  static BigInt hashToScalar(String data) {
    final digest = sha256.convert(utf8.encode(data));
    return BigInt.parse('0x${digest.toString()}') % Q;
  }

  static ZKPProof createProof(BigInt privateKey, BigInt publicKey, BigInt challenge) {
    final k = _randBelow(Q);
    final t = G.modPow(k, P);

    final c = challenge;
    final s = (k + c * privateKey) % Q;

    return ZKPProof(
      commitment: t,
      challenge: c,
      response: s,
      publicKey: publicKey,
    );
  }

  static bool verifyProof(
    BigInt publicKey,
    BigInt commitment,
    BigInt challenge,
    BigInt response,
  ) {
    final lhs = G.modPow(response, P);
    final rhs = (commitment * publicKey.modPow(challenge, P)) % P;
    return lhs == rhs;
  }

  static BigInt computeChallenge(String nonce, BigInt publicKey) {
    return hashToScalar(nonce + publicKey.toString());
  }
}

class ZKPProof {
  final BigInt commitment;
  final BigInt challenge;
  final BigInt response;
  final BigInt publicKey;

  ZKPProof({
    required this.commitment,
    required this.challenge,
    required this.response,
    required this.publicKey,
  });

  Map<String, String> toJson() => {
        'commitment': commitment.toString(),
        'challenge': challenge.toString(),
        'response': response.toString(),
        'public_key': publicKey.toString(),
      };

  factory ZKPProof.fromJson(Map<String, dynamic> json) {
    return ZKPProof(
      commitment: BigInt.parse(json['commitment']),
      challenge: BigInt.parse(json['challenge']),
      response: BigInt.parse(json['response']),
      publicKey: BigInt.parse(json['public_key']),
    );
  }
}

class PasswordHasher {
  static BigInt deriveKeyFromPassword(String password) {
    final bytes = utf8.encode(password);
    BigInt result = BigInt.zero;
    BigInt base = BigInt.from(31);
    final Q = ZKPSchnorr.Q;

    for (var i = 0; i < 100000; i++) {
      result = (result + base.modPow(BigInt.from(bytes[i % bytes.length]), Q)) % Q;
    }

    final digest = sha256.convert(bytes);
    final hashBytes = digest.bytes;
    final hashInt = BigInt.parse(
      '0x${hashBytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join('')}',
    );
    return (hashInt % (Q - BigInt.from(2))) + BigInt.from(2);
  }
}