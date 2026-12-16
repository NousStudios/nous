import 'dart:io';

import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';

/// Centraliza a regra de isolamento (tenant) no balcão/servidor local.
/// Impede que o servidor aceite, grave, toque som ou retransmita eventos de PDV
/// (pedidos, estoque, mesas, clientes, loja) pertencentes a lojas que não são
/// operadas por este balcão.
class AutorizadorLojaBalcao {
  AutorizadorLojaBalcao._();

  /// Retorna a [Loja] autorizada caso [lojaIdBruto] seja efetivamente hospedada
  /// ou operada pelo balcão atual; caso contrário retorna `null`.
  static Loja? obterLojaHospedada({
    required String? lojaIdBruto,
    required Loja? lojaAtiva,
    required PdvProvider? pdvProvider,
    String? cpfOperadorBalcao,
  }) {
    final lojaIdAlvo = PdvProvider.normalizarIdLoja((lojaIdBruto ?? '').trim());
    if (lojaIdAlvo.isEmpty) {
      return null;
    }

    if (lojaIdAlvo == PdvProvider.idLojaColetivaNous) {
      return null;
    }

    if (lojaAtiva != null &&
        PdvProvider.normalizarIdLoja(lojaAtiva.id) == lojaIdAlvo) {
      return lojaAtiva;
    }

    if (pdvProvider == null) {
      return null;
    }

    final lojaCandidata = pdvProvider.buscarPorId(lojaIdAlvo);
    if (lojaCandidata == null) {
      return null;
    }

    final cpfNorm = _normalizarCpf(
      cpfOperadorBalcao?.isNotEmpty == true
          ? cpfOperadorBalcao!
          : (pdvProvider.cpfAtual ?? ''),
    );

    if (cpfNorm.length != 11) {
      return null;
    }

    final ehDono = _normalizarCpf(lojaCandidata.cpfDonoOriginal) == cpfNorm;
    final ehMembro = lojaCandidata.membros.any(
      (m) => _normalizarCpf(m.cpf) == cpfNorm,
    );

    return (ehDono || ehMembro) ? lojaCandidata : null;
  }

  static String? extrairCpfRemetente(HttpRequest request) {
    final cpf =
        _normalizarCpf(request.headers.value('x-cpf-remetente') ?? '');
    return cpf.isEmpty ? null : cpf;
  }

  static bool remetenteEhDono(String? cpfRemetente, Loja loja) {
    final cpf = _normalizarCpf(cpfRemetente ?? '');
    if (cpf.isEmpty) return false;
    return cpf == _normalizarCpf(loja.cpfDonoOriginal);
  }

  static bool cpfTemPermissao(
    String? cpf,
    Loja loja,
    String chavePermissao,
  ) {
    final cpfNorm = _normalizarCpf(cpf ?? '');
    if (cpfNorm.isEmpty) return true;
    if (cpfNorm == _normalizarCpf(loja.cpfDonoOriginal)) return true;
    for (final m in loja.membros) {
      if (_normalizarCpf(m.cpf) == cpfNorm) {
        return loja.temPermissaoPapel(m.papel.name, chavePermissao);
      }
    }
    return false;
  }

  static bool remetenteTemPermissao(
    HttpRequest request,
    Loja loja,
    String chavePermissao, {
    bool exigirIdentificacao = false,
  }) {
    final cpfRemetente = extrairCpfRemetente(request);
    if (cpfRemetente == null) return !exigirIdentificacao;
    return cpfTemPermissao(cpfRemetente, loja, chavePermissao);
  }

  /// Valida se o header `x-cpf-remetente` pertence ao dono ou a um membro ativo da [loja].
  /// Quando [exigirIdentificacao] for `true` (ex.: túnel Cloudflare), exige o header.
  static bool remetenteHttpAutorizado(
    HttpRequest request,
    Loja loja, {
    bool exigirIdentificacao = false,
  }) {
    final cpfRemetente =
        _normalizarCpf(request.headers.value('x-cpf-remetente') ?? '');
    if (cpfRemetente.isEmpty) return !exigirIdentificacao;
    final donoNorm = _normalizarCpf(loja.cpfDonoOriginal);
    return cpfRemetente == donoNorm ||
        loja.membros.any((m) => _normalizarCpf(m.cpf) == cpfRemetente);
  }

  static String _normalizarCpf(String cpf) => cpf.replaceAll(RegExp(r'\D'), '');
}
