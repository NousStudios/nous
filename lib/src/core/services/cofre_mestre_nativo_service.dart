import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Cofre de Envelope Encryption nativo do sistema operacional:
/// guarda uma única Chave Mestra AES-256 no cofre seguro do SO
/// (Android Keystore / Windows DPAPI / iOS Keychain / Linux libsecret)
/// e cifra/decifra as chaves privadas Ed25519 e X25519 persistidas no SQLite.
class CofreMestreNativoService {
  CofreMestreNativoService._();

  static const String _chaveStorage = 'nous_chave_mestra_cofre_v1';
  static const String prefixoCifrado = 'enc:v1:';

  static final AesGcm _aesGcm = AesGcm.with256bits();
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static SecretKey? _chaveMestraCache;
  static bool _storageIndisponivel = false;

  /// Verifica se o valor armazenado já está cifrado por este cofre nativo.
  static bool ehCifrada(String valor) => valor.startsWith(prefixoCifrado);

  /// Permite injetar uma chave mestra determinística em testes unitários.
  @visibleForTesting
  static void definirChaveMestraParaTeste(SecretKey? chave) {
    _chaveMestraCache = chave;
    _storageIndisponivel = false;
  }

  /// Limpa o cache da chave mestra em memória (ex.: testes ou reset).
  static void limparCache() {
    _chaveMestraCache = null;
    _storageIndisponivel = false;
  }

  static Future<SecretKey?> _obterOuGerarChaveMestra() async {
    if (_chaveMestraCache != null) return _chaveMestraCache;
    if (_storageIndisponivel) return null;

    try {
      final existenteB64 = await _storage.read(key: _chaveStorage);
      if (existenteB64 != null && existenteB64.isNotEmpty) {
        final bytes = base64Decode(existenteB64);
        if (bytes.length == 32) {
          _chaveMestraCache = SecretKey(bytes);
          return _chaveMestraCache;
        }
      }

      final rng = Random.secure();
      final novaBytes = List<int>.generate(32, (_) => rng.nextInt(256));
      await _storage.write(
        key: _chaveStorage,
        value: base64Encode(novaBytes),
      );
      _chaveMestraCache = SecretKey(novaBytes);
      return _chaveMestraCache;
    } catch (e) {
      // Em ambientes sem canal nativo (ex.: testes unitários puros em Dart),
      // degrada com segurança sem interromper o funcionamento.
      _storageIndisponivel = true;
      debugPrint(
        '[CofreMestreNativoService] Cofre nativo indisponível neste ambiente: $e',
      );
      return null;
    }
  }

  /// Cifra uma chave privada em hex usando AES-GCM-256 com a Chave Mestra do SO.
  /// Se o valor já estiver cifrado ou o cofre nativo não estiver disponível
  /// (ambiente de teste), retorna o valor de forma segura.
  static Future<String> cifrarChavePrivada(String privHex) async {
    if (privHex.isEmpty || ehCifrada(privHex)) return privHex;
    final chaveMestra = await _obterOuGerarChaveMestra();
    if (chaveMestra == null) return privHex;

    final nonce = _aesGcm.newNonce();
    final box = await _aesGcm.encrypt(
      utf8.encode(privHex),
      secretKey: chaveMestra,
      nonce: nonce,
    );
    return '$prefixoCifrado'
        '${base64Encode(box.nonce)}:'
        '${base64Encode(box.cipherText)}:'
        '${base64Encode(box.mac.bytes)}';
  }

  /// Decifra uma chave privada cifrada pelo cofre nativo.
  /// Se o valor for legado (hex sem prefixo `enc:v1:`), devolve-o diretamente
  /// para permitir migração automática sem perda de identidade.
  static Future<String> decifrarChavePrivada(String armazenado) async {
    if (armazenado.isEmpty || !ehCifrada(armazenado)) return armazenado;
    final chaveMestra = await _obterOuGerarChaveMestra();
    if (chaveMestra == null) return '';

    final partes = armazenado.substring(prefixoCifrado.length).split(':');
    if (partes.length != 3) return '';

    try {
      final box = SecretBox(
        base64Decode(partes[1]),
        nonce: base64Decode(partes[0]),
        mac: Mac(base64Decode(partes[2])),
      );
      final claro = await _aesGcm.decrypt(box, secretKey: chaveMestra);
      return utf8.decode(claro);
    } catch (e) {
      debugPrint(
        '[CofreMestreNativoService] Falha ao decifrar chave privada: $e',
      );
      return '';
    }
  }
}
