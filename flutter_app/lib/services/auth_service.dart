import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:crypto/crypto.dart';
import '../crypto/zkp_core.dart';

class AuthService {
  // For emulator: 10.0.2.2, For USB: 127.0.0.1, For network: use your IP
  static const String _baseUrl = 'http://192.168.29.175:8000/api/v1';
  BigInt? _privateKey;
  BigInt? _publicKey;
  String? _sessionId;
  String? _nonce;
  String? _username;
  bool _debugMode = false;
  bool _isAuthenticated = false;

  bool get isAuthenticated => _isAuthenticated;
  bool get isDebugMode => _debugMode;

  Future<void> loadKeys() async {
    try {
      final file = File('/data/zkp_keys.txt');
      if (await file.exists()) {
        final content = await file.readAsString();
        final lines = content.split('\n');
        for (var line in lines) {
          if (line.startsWith('private:')) {
            _privateKey = BigInt.parse(line.split(':')[1]);
          } else if (line.startsWith('public:')) {
            _publicKey = BigInt.parse(line.split(':')[1]);
          } else if (line.startsWith('username:')) {
            _username = line.split(':')[1];
          }
        }
        if (_privateKey != null && _publicKey != null) {
          _isAuthenticated = true;
        }
      }
    } catch (e) {
      debugPrint('[ZKP] Load keys error: $e');
    }
  }

  void setDebugMode(bool mode) {
    _debugMode = mode;
  }

  void debugPrint(String msg) {
    if (_debugMode) {
      print(msg);
    }
  }

  Map<String, String>? get keys {
    if (_privateKey == null || _publicKey == null) return null;
    return {
      'private_key': _privateKey.toString(),
      'public_key': _publicKey.toString(),
    };
  }

  Future<bool> register(String username, String password) async {
    try {
      _privateKey = PasswordHasher.deriveKeyFromPassword(password);
      _publicKey = ZKPSchnorr.derivePublicKey(_privateKey!);
      _username = username;

      final response = await http.post(
        Uri.parse('$_baseUrl/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': username,
          'public_key': _publicKey.toString(),
        }),
      );

      if (response.statusCode == 200) {
        await _saveKeys(username);
        _isAuthenticated = true;
        debugPrint('[ZKP] Registered: pk=$_publicKey');
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('[ZKP] Register error: $e');
      return false;
    }
  }

  Future<void> _saveKeys(String username) async {
    try {
      final dir = Directory('/data');
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final file = File('/data/zkp_keys.txt');
      await file.writeAsString('private:${_privateKey}\npublic:${_publicKey}\nusername:$username');
    } catch (e) {
      debugPrint('[ZKP] Save keys error: $e');
    }
  }

  Future<Map<String, dynamic>?> loginInit() async {
    try {
      if (_username == null) return null;

      final response = await http.post(
        Uri.parse('$_baseUrl/login/init'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': _username}),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        _sessionId = data['session_id'];
        _nonce = data['nonce'];
        debugPrint('[ZKP] Login init: session=$_sessionId');
        return data;
      }
      return null;
    } catch (e) {
      debugPrint('[ZKP] Login init error: $e');
      return null;
    }
  }

  Future<String?> loginVerify() async {
    try {
      if (_sessionId == null || _nonce == null || _privateKey == null || _publicKey == null) {
        return null;
      }

      final challenge = ZKPSchnorr.computeChallenge(_nonce!, _publicKey!);
      final proof = ZKPSchnorr.createProof(_privateKey!, _publicKey!, challenge);

      debugPrint('[ZKP] Proof: t=${proof.commitment}, c=${proof.challenge}, s=${proof.response}');

      final response = await http.post(
        Uri.parse('$_baseUrl/login/verify'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'session_id': _sessionId,
          'commitment': proof.commitment.toString(),
          'response': proof.response.toString(),
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final token = data['access_token'];
        _isAuthenticated = true;
        debugPrint('[ZKP] Login verified!');
        return token;
      }
      return null;
    } catch (e) {
      debugPrint('[ZKP] Login verify error: $e');
      return null;
    }
  }

  Future<void> logout() async {
    _sessionId = null;
    _nonce = null;
    _isAuthenticated = false;
  }

  String? get sessionId => _sessionId;
  String? get nonce => _nonce;
  BigInt? get privateKey => _privateKey;
  BigInt? get publicKey => _publicKey;
}