import 'dart:io';

import 'package:nous/src/core/services/assinatura_http_helper.dart';
import 'package:nous/src/features/pdv/models/cargo_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/services/loja/pedidos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/loja/turnos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Atende `GET /api/loja/financeiro_periodo` no servidor balcão,
/// retornando os registros completos do SQLite para o período solicitado
/// para garantir equivalência total entre PC e dispositivos móveis.
class FinanceiroPeriodoServidorHelper {
  FinanceiroPeriodoServidorHelper._();

  static Future<bool> atender(
    HttpRequest request, {
    required ServidorRedeLocal servidor,
  }) async {
    final lojaIdParam = request.uri.queryParameters['lojaId']?.trim() ?? '';
    final lojaAtual = AutorizadorLojaBalcao.obterLojaHospedada(
      lojaIdBruto: lojaIdParam,
      lojaAtiva: servidor.lojaAtiva,
      pdvProvider: servidor.pdvProvider,
      cpfOperadorBalcao: servidor.authProvider?.contaAtual?.cpf,
    );

    if (lojaAtual == null) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'erro': 'Loja não hospedada neste balcão.'},
        statusCode: HttpStatus.notFound,
      );
      return true;
    }

    final ehLocal = AssinaturaHttpHelper.ehLoopbackDireto(request);
    final viaTunel = AssinaturaHttpHelper.veioViaTunel(request);
    final authHttp = await AssinaturaHttpHelper.verificarRequisicao(
      request,
      exigirAssinatura: !ehLocal,
      exigirChavePublica: viaTunel,
    );
    if (!authHttp.autorizado) {
      ServidorRedeLocal.responderJson(
        request,
        {'sucesso': false, 'erro': authHttp.motivo},
        statusCode: authHttp.statusErro,
      );
      return true;
    }

    if (!AutorizadorLojaBalcao.remetenteHttpAutorizado(
      request,
      lojaAtual,
      exigirIdentificacao: !ehLocal,
    )) {
      ServidorRedeLocal.responderJson(
        request,
        {
          'sucesso': false,
          'erro': 'Apenas membros autorizados podem consultar o financeiro.',
        },
        statusCode: HttpStatus.forbidden,
      );
      return true;
    }

    if (!AutorizadorLojaBalcao.remetenteTemPermissao(
      request,
      lojaAtual,
      PermissaoLojaConst.usarFinanceiro,
      exigirIdentificacao: !ehLocal,
    )) {
      ServidorRedeLocal.responderJson(
        request,
        {
          'sucesso': false,
          'erro': 'Seu papel na loja não tem permissão para consultar o financeiro.',
        },
        statusCode: HttpStatus.forbidden,
      );
      return true;
    }

    final desdeStr = request.uri.queryParameters['desde'];
    final ateStr = request.uri.queryParameters['ate'];
    final desde =
        desdeStr != null && desdeStr.isNotEmpty ? DateTime.tryParse(desdeStr) : null;
    final ate =
        ateStr != null && ateStr.isNotEmpty ? DateTime.tryParse(ateStr) : null;

    final pedidosPeriodo = await LojasService.carregarPedidosPaginados(
      lojaId: lojaAtual.id,
      limite: null,
      dataInicio: desde,
      dataFim: ate,
      incluirExcluidos: true,
    );
    final fiadosPeriodo = await PedidosRepositorioLoja.carregarComPagamentosFiado(
      lojaId: lojaAtual.id,
      dataInicio: desde,
      dataFim: ate,
    );
    final mapaPedidos = <String, PedidoLoja>{
      for (final p in pedidosPeriodo) p.id: p,
      for (final p in fiadosPeriodo) p.id: p,
    };
    for (final p in lojaAtual.pedidosLoja) {
      if (desde != null && p.dataHora.isBefore(desde)) continue;
      if (ate != null && p.dataHora.isAfter(ate)) continue;
      mapaPedidos.putIfAbsent(p.id, () => p);
    }

    final movimentos = await LojasService.carregarMovimentosPaginados(
      lojaId: lojaAtual.id,
      limite: null,
      dataInicio: desde,
      dataFim: ate,
    );
    final pagamentos = await LojasService.carregarPagamentosPaginados(
      lojaId: lojaAtual.id,
      limite: null,
      dataInicio: desde,
      dataFim: ate,
    );
    final gastosDiarios = await LojasService.carregarGastosDiariosPaginados(
      lojaId: lojaAtual.id,
      limite: null,
      dataInicio: desde,
      dataFim: ate,
    );
    final turnos = await TurnosRepositorioLoja.carregarPaginado(
      lojaId: lojaAtual.id,
      limite: null,
      dataInicio: desde,
      dataFim: ate,
    );

    ServidorRedeLocal.responderJson(request, {
      'sucesso': true,
      'lojaId': lojaAtual.id,
      'pedidos': mapaPedidos.values.map((p) => p.toJson()).toList(),
      'movimentos': movimentos.map((m) => m.toJson()).toList(),
      'pagamentos': pagamentos.map((p) => p.toJson()).toList(),
      'gastosDiarios': gastosDiarios.map((g) => g.toJson()).toList(),
      'turnosCaixa': turnos.map((t) => t.toJson()).toList(),
    });
    return true;
  }
}
