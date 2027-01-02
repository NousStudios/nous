import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';

/// Resultado da validação criptográfica Ed25519 de uma requisição HTTP.
class ResultadoAuthHttp {
  final bool autorizado;
  final bool autenticadoComChave;
  final String cpfRemetente;
  final int statusErro;
  final String motivo;

  const ResultadoAuthHttp({
    required this.autorizado,
    this.autenticadoComChave = false,
    this.cpfRemetente = '',
    this.statusErro = HttpStatus.unauthorized,
    this.motivo = '',
  });
}

/// Autenticação HTTP ponta a ponta com headers Ed25519 e proteção anti-replay:
/// `x-cpf-remetente`, `x-assinatura-ed25519`, `x-assinado-em` e `x-nonce`.
class AssinaturaHttpHelper {
  AssinaturaHttpHelper._();

  static const String headerCpf = 'x-cpf-remetente';
  static const String headerAssinatura = 'x-assinatura-ed25519';
  static const String headerAssinadoEm = 'x-assinado-em';
  static const String headerNonce = 'x-nonce';

  static final Random _rng = Random.secure();
  static final Map<String, DateTime> _noncesVistos = <String, DateTime>{};
  static const Duration _toleranciaFuturo = Duration(minutes: 5);
  static const Duration _janelaNonce = Duration(minutes: 30);
  static const int _maxNoncesEmMemoria = 5000;

  @visibleForTesting
  static void limparNoncesParaTestes() => _noncesVistos.clear();

  static String _normCpf(String? raw) =>
      (raw ?? '').replaceAll(RegExp(r'\D'), '');

  static String _gerarNonce() {
    final bytes = List<int>.generate(12, (_) => _rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static final Sha256 _sha256 = Sha256();

  static Future<String> _hashCorpo(String corpo) async {
    final hash = await _sha256.hash(utf8.encode(corpo));
    return hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String _normalizarQuery(Map<String, String> queryParams) {
    if (queryParams.isEmpty) return '';
    final chaves = queryParams.keys.toList()..sort();
    return chaves
        .map((k) =>
            '${Uri.encodeQueryComponent(k)}=${Uri.encodeQueryComponent(queryParams[k] ?? '')}')
        .join('&');
  }

  static Future<String> _mensagemCanonica({
    required String metodo,
    required String path,
    required String queryNormalizada,
    required String cpf,
    required String assinadoEm,
    required String nonce,
    required String corpo,
  }) async =>
      '${metodo.toUpperCase()}|$path|$queryNormalizada|$cpf|$assinadoEm|$nonce|${await _hashCorpo(corpo)}';

  static bool veioViaTunel(HttpRequest request) {
    final ehLoopback = request.connectionInfo?.remoteAddress.isLoopback ?? false;
    if (!ehLoopback) return false;
    return (request.headers.value('cf-connecting-ip')?.trim().isNotEmpty ??
            false) ||
        (request.headers.value('x-forwarded-for')?.trim().isNotEmpty ?? false) ||
        request.headers.value('cf-ray') != null;
  }

  static bool ehLoopbackDireto(HttpRequest request) {
    final ehLoopback = request.connectionInfo?.remoteAddress.isLoopback ?? false;
    return ehLoopback && !veioViaTunel(request);
  }

  /// Anexa os headers de autenticação Ed25519 à requisição HTTP do cliente.
  static Future<void> assinarRequisicao(
    HttpClientRequest request, {
    required String? cpf,
    String corpo = '',
  }) async {
    final cpfLimpo = _normCpf(cpf);
    if (cpfLimpo.length != 11) return;
    request.headers.set(headerCpf, cpfLimpo);
    try {
      await CriptografiaService.obterOuGerarChavePublica(cpfLimpo);
      final assinadoEm = DateTime.now().toUtc().toIso8601String();
      final nonce = _gerarNonce();
      final msg = await _mensagemCanonica(
        metodo: request.method,
        path: request.uri.path,
        queryNormalizada: _normalizarQuery(request.uri.queryParameters),
        cpf: cpfLimpo,
        assinadoEm: assinadoEm,
        nonce: nonce,
        corpo: corpo,
      );
      final sig = await CriptografiaService.assinarDados(
        cpf: cpfLimpo,
        mensagem: msg,
      );
      if (sig != null && sig.isNotEmpty) {
        request.headers.set(headerAssinatura, sig);
        request.headers.set(headerAssinadoEm, assinadoEm);
        request.headers.set(headerNonce, nonce);
      }
    } catch (e) {
      debugPrint('[AssinaturaHttpHelper] Erro ao assinar HTTP: $e');
    }
  }

  /// Verifica headers Ed25519 em uma requisição HTTP recebida no servidor.
  /// - Rejeita sempre assinatura parcial, expirada, futura, com replay ou inválida.
  /// - Se [exigirAssinatura] for `true`, rejeita ausência de assinatura.
  /// - Se [cpfEsperado] for informado, exige `cpfRemetente == cpfEsperado`.
  static Future<ResultadoAuthHttp> verificarRequisicao(
    HttpRequest request, {
    String corpo = '',
    bool exigirAssinatura = false,
    bool exigirChavePublica = false,
    String? cpfEsperado,
  }) async {
    final cpf = _normCpf(request.headers.value(headerCpf));
    final sig = (request.headers.value(headerAssinatura) ?? '').trim();
    final assinadoEm = (request.headers.value(headerAssinadoEm) ?? '').trim();
    final nonce = (request.headers.value(headerNonce) ?? '').trim();
    final alvoNorm = _normCpf(cpfEsperado);

    final algumSig = sig.isNotEmpty || assinadoEm.isNotEmpty || nonce.isNotEmpty;
    final todosSig = sig.isNotEmpty && assinadoEm.isNotEmpty && nonce.isNotEmpty;

    if (algumSig && (!todosSig || cpf.length != 11)) {
      return const ResultadoAuthHttp(
        autorizado: false,
        motivo: 'Cabeçalhos de assinatura Ed25519 incompletos.',
      );
    }

    if (alvoNorm.length == 11 && cpf.isNotEmpty && cpf != alvoNorm) {
      return const ResultadoAuthHttp(
        autorizado: false,
        statusErro: HttpStatus.forbidden,
        motivo: 'CPF remetente diverge da conta solicitada.',
      );
    }

    if (!todosSig) {
      if (exigirAssinatura) {
        return ResultadoAuthHttp(
          autorizado: false,
          cpfRemetente: cpf,
          motivo: 'Assinatura Ed25519 obrigatória ausente.',
        );
      }
      return ResultadoAuthHttp(autorizado: true, cpfRemetente: cpf);
    }

    final dataAssinatura = DateTime.tryParse(assinadoEm)?.toUtc();
    final agoraUtc = DateTime.now().toUtc();
    if (dataAssinatura == null ||
        dataAssinatura.isAfter(agoraUtc.add(_toleranciaFuturo)) ||
        agoraUtc.difference(dataAssinatura) > _janelaNonce) {
      return ResultadoAuthHttp(
        autorizado: false,
        cpfRemetente: cpf,
        motivo: 'Timestamp de assinatura inválido ou expirado.',
      );
    }

    if (_noncesVistos.length >= 500) {
      _noncesVistos.removeWhere(
        (_, dt) => agoraUtc.difference(dt) > _janelaNonce,
      );
      if (_noncesVistos.length >= _maxNoncesEmMemoria) {
        final excedente = _noncesVistos.length - _maxNoncesEmMemoria + 1;
        final ordenados = _noncesVistos.entries.toList()
          ..sort((a, b) => a.value.compareTo(b.value));
        for (var i = 0; i < excedente && i < ordenados.length; i++) {
          _noncesVistos.remove(ordenados[i].key);
        }
      }
    }
    final chaveReplay = '$cpf|$nonce';
    final vistoEm = _noncesVistos[chaveReplay];
    if (vistoEm != null && agoraUtc.difference(vistoEm) <= _janelaNonce) {
      return ResultadoAuthHttp(
        autorizado: false,
        cpfRemetente: cpf,
        motivo: 'Nonce HTTP reutilizado (replay bloqueado).',
      );
    }

    final conta = await ContasNousService.buscarPorCpf(cpf);
    final chavePub = conta?.chavePublica.trim() ?? '';
    if (chavePub.isEmpty) {
      if (exigirChavePublica) {
        return ResultadoAuthHttp(
          autorizado: false,
          cpfRemetente: cpf,
          motivo: 'Chave pública não sincronizada para o CPF remetente.',
        );
      }
      // Sem verificação criptográfica não gravamos nonce para evitar DoS de memória.
      return ResultadoAuthHttp(autorizado: true, cpfRemetente: cpf);
    }

    final msg = await _mensagemCanonica(
      metodo: request.method,
      path: request.uri.path,
      queryNormalizada: _normalizarQuery(request.uri.queryParameters),
      cpf: cpf,
      assinadoEm: assinadoEm,
      nonce: nonce,
      corpo: corpo,
    );
    final ok = await CriptografiaService.verificarAssinatura(
      mensagem: msg,
      assinaturaHex: sig,
      chavePublicaHex: chavePub,
    );
    if (!ok) {
      unawaited(
        LogDiagnosticoService.registrar(
          'SEGURANCA_HTTP',
          'Assinatura HTTP Ed25519 inválida para CPF $cpf em ${request.method} ${request.uri.path}.',
        ),
      );
      return ResultadoAuthHttp(
        autorizado: false,
        cpfRemetente: cpf,
        motivo: 'Assinatura Ed25519 inválida.',
      );
    }

    _noncesVistos[chaveReplay] = agoraUtc;
    return ResultadoAuthHttp(
      autorizado: true,
      autenticadoComChave: true,
      cpfRemetente: cpf,
    );
  }
}
