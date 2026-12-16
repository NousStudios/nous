import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/contrato_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/escala_trabalho_membro.dart';
import 'package:nous/src/features/pdv/models/gasto_diario.dart';
import 'package:nous/src/features/pdv/models/gasto_fixo.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_ponto_membro.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_caixa_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_estoque_financeiro_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_gastos_ponto_helper.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Mixin de operações financeiras, gastos, estoque, ponto e turnos de caixa do [PdvProvider].
mixin PdvOperacoesFinanceirasMixin on ChangeNotifier {
  Loja? buscarPorId(String id);
  void mutarLojaInterno(String lojaId, Loja? Function(Loja) mutador);
  Future<void> mutarLojaAsyncInterno(
    String lojaId,
    FutureOr<Loja?> Function(Loja) mutador,
  );

  void adicionarGastoDiario(String lojaId, GastoDiario gasto) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.adicionarGastoDiario(l, gasto),
      );

  void removerGastoDiario(String lojaId, String gastoId) {
    final loja = buscarPorId(lojaId);
    final idx = loja?.gastosDiarios.indexWhere((g) => g.id == gastoId) ?? -1;
    if (loja != null && idx != -1) {
      LojasService.gravarTombstoneGastoDiario(
        lojaId,
        loja.gastosDiarios[idx],
      );
    } else {
      LojasService.excluirGastoDiarioIndividual(lojaId, gastoId);
    }
    mutarLojaInterno(
      lojaId,
      (l) => PdvGastosPontoHelper.removerGastoDiario(l, gastoId),
    );
  }

  void quitarGastoDiario(String lojaId, String gastoId) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.quitarGastoDiario(l, gastoId),
      );

  void adicionarGastoFixo(String lojaId, GastoFixo gasto) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.adicionarGastoFixo(l, gasto),
      );

  void removerGastoFixo(String lojaId, String gastoId) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.removerGastoFixo(l, gastoId),
      );

  void alternarAtivoGastoFixo(String lojaId, String gastoId) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.alternarAtivoGastoFixo(l, gastoId),
      );

  void salvarContratoTrabalho(String lojaId, ContratoTrabalhoMembro contrato) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.salvarContratoTrabalho(l, contrato),
      );

  void registrarPonto(String lojaId, RegistroPontoMembro ponto) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.registrarPonto(l, ponto),
      );

  void finalizarPonto(
    String lojaId,
    String pontoId,
    DateTime dataHoraSaida,
  ) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.finalizarPonto(l, pontoId, dataHoraSaida),
      );

  void salvarEscalaTrabalho(String lojaId, EscalaTrabalhoMembro escala) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.salvarEscalaTrabalho(l, escala),
      );

  void quitarPagamentoFuncionario(String lojaId, String pagamentoId) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.quitarPagamentoFuncionario(l, pagamentoId),
      );

  void quitarCompraEstoque(String lojaId, String movimentoId) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvGastosPontoHelper.quitarCompraEstoque(l, movimentoId),
      );

  void adicionarMovimentoEstoque(String lojaId, MovimentoEstoque movimento) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvEstoqueFinanceiroHelper.adicionarMovimentoEstoque(
          l,
          movimento,
        ),
      );

  void removerMovimentoEstoque(String lojaId, String movimentoId) {
    MovimentoEstoque? removido;
    mutarLojaInterno(
      lojaId,
      (l) {
        removido = l.movimentosEstoque
            .where((m) => m.id == movimentoId)
            .firstOrNull;
        return PdvEstoqueFinanceiroHelper.removerMovimentoEstoque(
          l,
          movimentoId,
        );
      },
    );
    if (removido != null) {
      final tombstone = removido!.copyWith(
        excluido: true,
        atualizadaEm: RelogioRedeService.agora().toUtc(),
      );
      LojasService.gravarTombstoneMovimentoEstoque(lojaId, tombstone);
      if (ServidorRedeLocal().ativo) {
        ServidorRedeLocal().notificarTodos({
          'tipo': 'estoque_atualizado',
          'lojaId': lojaId,
          'movimento': tombstone.toJson(),
        });
      } else {
        ClienteRedeLocal().enviarMovimentoEstoque(tombstone, lojaId: lojaId);
      }
    } else {
      LojasService.excluirMovimentoEstoqueIndividual(lojaId, movimentoId);
    }
  }

  void adicionarPagamentoFuncionario(
    String lojaId,
    PagamentoFuncionario pagamento,
  ) =>
      mutarLojaInterno(
        lojaId,
        (l) => PdvEstoqueFinanceiroHelper.adicionarPagamentoFuncionario(
          l,
          pagamento,
        ),
      );

  void removerPagamentoFuncionario(String lojaId, String pagamentoId) {
    mutarLojaInterno(
      lojaId,
      (l) {
        final existente = l.pagamentosFuncionarios
            .where((p) => p.id == pagamentoId)
            .firstOrNull;
        if (existente == null) {
          return PdvEstoqueFinanceiroHelper.removerPagamentoFuncionario(
            l,
            pagamentoId,
          );
        }
        final tombstone = existente.copyWith(
          excluido: true,
          atualizadaEm: RelogioRedeService.agora().toUtc(),
        );
        final atualizados = l.pagamentosFuncionarios
            .map((p) => p.id == pagamentoId ? tombstone : p)
            .toList();
        return l.copyWith(pagamentosFuncionarios: atualizados);
      },
    );
  }

  TurnoCaixa? turnoCaixaAberto(String lojaId) =>
      buscarPorId(lojaId)?.turnoCaixaAberto;

  Future<void> abrirCaixa(
    String lojaId,
    double saldoInicial, {
    required String cpf,
    required String nome,
  }) =>
      mutarLojaAsyncInterno(
        lojaId,
        (l) => PdvCaixaHelper.abrirCaixa(
          l,
          saldoInicial: saldoInicial,
          cpf: cpf,
          nome: nome,
        ),
      );

  Future<void> registrarMovimentoCaixa(
    String lojaId, {
    required TipoMovimentoCaixa tipo,
    required double valor,
    required String motivo,
    required String cpf,
    required String nome,
  }) =>
      mutarLojaAsyncInterno(
        lojaId,
        (l) => PdvCaixaHelper.registrarMovimentoCaixa(
          l,
          tipo: tipo,
          valor: valor,
          motivo: motivo,
          cpf: cpf,
          nome: nome,
        ),
      );

  Future<void> fecharCaixa(
    String lojaId,
    double saldoInformado, {
    required String cpf,
    required String nome,
    String observacao = '',
  }) async {
    final lojaAtual = buscarPorId(lojaId);
    final aberto = lojaAtual?.turnoCaixaAberto;
    List<PedidoLoja>? pedidosCompletosTurno;
    if (aberto != null && lojaAtual != null) {
      final doBanco = await LojasService.carregarPedidosPaginados(
        lojaId: lojaId,
        limite: null,
        dataInicio: aberto.dataAbertura,
      );
      final mapa = <String, PedidoLoja>{
        for (final p in doBanco) p.id: p,
        for (final p in lojaAtual.pedidosLoja) p.id: p,
      };
      pedidosCompletosTurno = mapa.values.toList();
    }
    await mutarLojaAsyncInterno(
      lojaId,
      (l) => PdvCaixaHelper.fecharCaixa(
        l,
        saldoInformado: saldoInformado,
        cpf: cpf,
        nome: nome,
        observacao: observacao,
        pedidosTurno: pedidosCompletosTurno,
      ),
    );
  }

  Future<void> excluirTurnoCaixa(String lojaId, String turnoId) async {
    final turnoAlvo = buscarPorId(lojaId)
        ?.turnosCaixa
        .where((t) => t.id == turnoId)
        .firstOrNull;
    await mutarLojaAsyncInterno(
      lojaId,
      (l) => PdvCaixaHelper.excluirTurnoCaixa(l, turnoId),
    );
    if (turnoAlvo != null) {
      await LojasService.gravarTombstoneTurno(lojaId, turnoAlvo);
    }
  }
}
