import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/criptografia_service.dart';
import 'package:nous/src/core/services/log_diagnostico_service.dart';
import 'package:nous/src/features/auth/services/contas_nous_service.dart';

/// Serviço de assinatura e verificação criptográfica Ed25519 para mutações
/// trafegadas via rede local / túnel HTTPS, prevenindo falsificação de identidade.
class AssinaturaRedeService {
  AssinaturaRedeService._();

  static final Random _rng = Random.secure();
  static final Map<String, DateTime> _noncesVistos = <String, DateTime>{};
  static const Duration _toleranciaFuturo = Duration(minutes: 5);
  static const Duration _janelaNonce = Duration(minutes: 30);

  static String _gerarNonce() {
    final bytes = List<int>.generate(12, (_) => _rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static void _limparNoncesExpirados(DateTime agoraUtc) {
    if (_noncesVistos.length < 500) return;
    _noncesVistos.removeWhere(
      (_, registradoEm) => agoraUtc.difference(registradoEm) > _janelaNonce,
    );
  }

  /// Limpa cache de nonces em memória (uso exclusivo em testes).
  @visibleForTesting
  static void limparCacheNoncesParaTestes() {
    _noncesVistos.clear();
  }

  static String _construirMensagemCanonica(
    Map<String, dynamic> payload,
    String assinanteCpf,
    String assinadoEm,
  ) {
    final copia = Map<String, dynamic>.from(payload)
      ..remove('assinaturaEd25519')
      ..remove('assinanteCpf')
      ..remove('assinadoEm');
    final tipo = copia['tipo']?.toString() ?? '';
    return '$tipo|$assinanteCpf|$assinadoEm|${jsonEncode(copia)}';
  }

  /// Assina um payload de rede com a chave privada Ed25519 do [cpf].
  static Future<Map<String, dynamic>> assinarPayload(
    Map<String, dynamic> payload,
    String cpf,
  ) async {
    final cpfLimpo = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfLimpo.length != 11) return payload;
    try {
      await CriptografiaService.obterOuGerarChavePublica(cpfLimpo);
      final assinadoEm = DateTime.now().toUtc().toIso8601String();
      final payloadComNonce = payload.containsKey('nonce')
          ? payload
          : {...payload, 'nonce': _gerarNonce()};
      final msg =
          _construirMensagemCanonica(payloadComNonce, cpfLimpo, assinadoEm);
      final sig = await CriptografiaService.assinarDados(
        cpf: cpfLimpo,
        mensagem: msg,
      );
      if (sig == null || sig.isEmpty) return payload;
      return {
        ...payloadComNonce,
        'assinanteCpf': cpfLimpo,
        'assinadoEm': assinadoEm,
        'assinaturaEd25519': sig,
      };
    } catch (e) {
      debugPrint('[AssinaturaRedeService] Erro ao assinar payload: $e');
      return payload;
    }
  }

  /// Extrai o CPF do autor declarado dentro de um evento `timeline_*` ou `usuario_atualizado`.
  static String _extrairCpfDeclarado(Map<String, dynamic> payload) {
    String norm(dynamic v) => (v?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
    if (payload['publicacao'] is Map) {
      return norm((payload['publicacao'] as Map)['autorCpf']);
    }
    if (payload['comentario'] is Map) {
      return norm((payload['comentario'] as Map)['autorCpf']);
    }
    if (payload['story'] is Map) {
      return norm((payload['story'] as Map)['autorCpf']);
    }
    if (payload['reacao'] is Map) {
      return norm((payload['reacao'] as Map)['usuarioCpf']);
    }
    if (payload['lista'] is Map) {
      return norm((payload['lista'] as Map)['donoCpf']);
    }
    if (payload['item'] is Map) {
      return norm((payload['item'] as Map)['usuarioCpf']);
    }
    if (payload['denuncia'] is Map) {
      return norm((payload['denuncia'] as Map)['denuncianteCpf']);
    }
    if (payload['feed'] is Map) {
      return norm((payload['feed'] as Map)['donoCpf']);
    }
    if (payload['usuario'] is Map) {
      return norm((payload['usuario'] as Map)['cpf']);
    }
    final cpfRaiz = norm(payload['usuarioCpf']);
    if (cpfRaiz.isNotEmpty) return cpfRaiz;
    final cpfRemetente = norm(payload['cpfRemetente']);
    if (cpfRemetente.isNotEmpty) return cpfRemetente;
    final cpfOperador = norm(payload['cpfOperador']);
    if (cpfOperador.isNotEmpty) return cpfOperador;
    return norm(payload['cpf']);
  }

  /// Indica se o payload trouxe campos parciais de assinatura (ex.: `assinaturaEd25519`
  /// sem `assinanteCpf` ou vice-versa), evitando bypass por omissão parcial.
  static bool temAssinaturaParcial(Map<String, dynamic> payload) {
    final assinatura = (payload['assinaturaEd25519'] as String? ?? '').trim();
    final assinanteCpf =
        (payload['assinanteCpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
    final assinadoEm = (payload['assinadoEm'] as String? ?? '').trim();
    final algum = assinatura.isNotEmpty ||
        assinanteCpf.isNotEmpty ||
        assinadoEm.isNotEmpty;
    final todos = assinatura.isNotEmpty &&
        assinanteCpf.isNotEmpty &&
        assinadoEm.isNotEmpty;
    return algum && !todos;
  }

  /// Verifica se o `assinanteCpf` do payload assinado confere com o header `x-cpf-remetente`.
  static bool assinanteConfereComRemetente(
    Map<String, dynamic> payload,
    String? cpfRemetenteHeader,
  ) {
    final assinante =
        (payload['assinanteCpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
    final header = (cpfRemetenteHeader ?? '').replaceAll(RegExp(r'\D'), '');
    if (assinante.isEmpty || header.isEmpty) return true;
    return assinante == header;
  }

  /// Verifica a assinatura Ed25519 do payload recebido no servidor.
  /// Rejeita payloads com assinatura inválida, replay de nonce, timestamp futuro
  /// ou tentativa de falsificar CPF de autor.
  static Future<bool> verificarPayload(
    Map<String, dynamic> payload, {
    bool exigirAssinatura = false,
    bool exigirChavePublica = false,
    bool verificarReplay = true,
  }) async {
    final assinatura = (payload['assinaturaEd25519'] as String? ?? '').trim();
    final assinanteCpf =
        (payload['assinanteCpf'] as String? ?? '').replaceAll(RegExp(r'\D'), '');
    final assinadoEm = (payload['assinadoEm'] as String? ?? '').trim();

    if (temAssinaturaParcial(payload)) {
      debugPrint('[AssinaturaRedeService] Bloqueado: campos de assinatura incompletos.');
      return false;
    }

    if (assinatura.isEmpty || assinanteCpf.isEmpty || assinadoEm.isEmpty) {
      if (exigirAssinatura) {
        debugPrint('[AssinaturaRedeService] Bloqueado: assinatura obrigatória ausente.');
        return false;
      }
      // Compatibilidade com nós legados na LAN sem chave assinante
      return true;
    }

    final dataAssinatura = DateTime.tryParse(assinadoEm)?.toUtc();
    if (dataAssinatura == null) {
      debugPrint('[AssinaturaRedeService] Bloqueado: assinadoEm inválido.');
      return false;
    }
    final agoraUtc = DateTime.now().toUtc();
    if (dataAssinatura.isAfter(agoraUtc.add(_toleranciaFuturo))) {
      debugPrint('[AssinaturaRedeService] Bloqueado: assinadoEm no futuro.');
      return false;
    }

    final nonce = (payload['nonce'] as String? ?? '').trim();
    if (verificarReplay &&
        nonce.isNotEmpty &&
        agoraUtc.difference(dataAssinatura) > _janelaNonce) {
      debugPrint('[AssinaturaRedeService] Bloqueado: nonce expirado por idade.');
      return false;
    }
    final chaveReplay = nonce.isNotEmpty
        ? '$assinanteCpf|$nonce'
        : '$assinanteCpf|sig:$assinatura';
    if (verificarReplay) {
      _limparNoncesExpirados(agoraUtc);
      final vistoEm = _noncesVistos[chaveReplay];
      if (vistoEm != null && agoraUtc.difference(vistoEm) <= _janelaNonce) {
        debugPrint('[AssinaturaRedeService] Bloqueado: replay detectado.');
        return false;
      }
    }

    final cpfDeclarado = _extrairCpfDeclarado(payload);
    if (cpfDeclarado.isNotEmpty && cpfDeclarado != assinanteCpf) {
      debugPrint(
        '[AssinaturaRedeService] Bloqueado: assinante $assinanteCpf tentou agir como $cpfDeclarado.',
      );
      return false;
    }

    final conta = await ContasNousService.buscarPorCpf(assinanteCpf);
    final chavePub = conta?.chavePublica.trim() ?? '';
    if (chavePub.isEmpty) {
      if (exigirChavePublica) {
        debugPrint(
          '[AssinaturaRedeService] Bloqueado: chave pública de $assinanteCpf não sincronizada.',
        );
        return false;
      }
      // Conta ainda não sincronizou chave pública; não bloqueia fluxo inicial
      return true;
    }

    final msg = _construirMensagemCanonica(payload, assinanteCpf, assinadoEm);
    final ok = await CriptografiaService.verificarAssinatura(
      mensagem: msg,
      assinaturaHex: assinatura,
      chavePublicaHex: chavePub,
    );
    if (!ok) {
      debugPrint(
        '[AssinaturaRedeService] Assinatura Ed25519 inválida para CPF $assinanteCpf.',
      );
      unawaited(
        LogDiagnosticoService.registrar(
          'SEGURANCA_REDE',
          'Assinatura Ed25519 inválida para CPF $assinanteCpf (tipo=${payload['tipo']}).',
        ),
      );
      return false;
    }

    if (verificarReplay) {
      _noncesVistos[chaveReplay] = agoraUtc;
    }
    return true;
  }
}
