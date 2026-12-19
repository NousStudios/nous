import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/agendamento_funcionamento.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/pedido_programado.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_operacoes_pedidos_helper.dart';
import 'package:nous/src/features/pdv/providers/helpers/pdv_pedidos_programados_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';

/// Mixin de agendamentos de funcionamento e pedidos programados do [PdvProvider].
mixin PdvAgendamentosMixin on ChangeNotifier {
  static const String _idLojaColetiva = 'loja_nous_coletiva';

  List<Loja> get lojas;
  Loja? buscarPorId(String id);
  Future<void> mutarLojaAsyncInterno(
    String lojaId,
    FutureOr<Loja?> Function(Loja) mutador,
  );
  Future<void> salvarEAtualizarInterno(Loja atualizada, {bool enfileirar = true});

  Future<void> atualizarAgendamentoLoja(
    String id,
    AgendamentoFuncionamento agendamento,
  ) =>
      mutarLojaAsyncInterno(
        id,
        (l) {
          final limpo = agendamento.copyWith(limparSobrescritaManual: true);
          return l.copyWith(
            agendamento: limpo,
            aberta: limpo.ativo
                ? limpo.estaNoPeriodoAtivo(RelogioRedeService.agora())
                : l.aberta,
            dadosAtualizadosEm: RelogioRedeService.agora(),
          );
        },
      );

  /// Avalia e aplica agendamentos automáticos (abertura/fechamento de lojas e
  /// ativação/desativação de itens) para lojas gerenciadas localmente.
  Future<void> verificarAgendamentosAutomaticos() async {
    if (ClienteRedeLocal().conectado) return;
    final agora = RelogioRedeService.agora();
    final ids = lojas
        .where((l) => l.id != _idLojaColetiva)
        .map((l) => l.id)
        .toList();
    for (final id in ids) {
      final loja = buscarPorId(id);
      if (loja == null) continue;

      bool mudou = false;
      bool novaAberta = loja.aberta;
      AgendamentoFuncionamento? novoAgendamento;
      if (loja.agendamento.ativo) {
        if (loja.agendamento.temSobrescritaManualAtiva(agora)) {
          // Lojista alterou manualmente (ex.: abriu fora do horário para testar).
          // Preserva a decisão até a próxima transição de janela agendada.
        } else {
          if (loja.agendamento.sobrescritaManualAte != null) {
            novoAgendamento = loja.agendamento.copyWith(
              limparSobrescritaManual: true,
            );
            mudou = true;
          }
          final deviaAbrir = loja.agendamento.estaNoPeriodoAtivo(agora);
          if (loja.aberta != deviaAbrir) {
            novaAberta = deviaAbrir;
            mudou = true;
          }
        }
      }

      bool mudouItens = false;
      final novosItens = loja.itensLoja.map((item) {
        if (!item.agendamento.ativo) return item;
        final deviaAtivar = item.agendamento.estaNoPeriodoAtivo(agora);
        if (item.ativo != deviaAtivar) {
          mudouItens = true;
          return item.copyWith(ativo: deviaAtivar);
        }
        return item;
      }).toList();

      if (mudou || mudouItens) {
        await mutarLojaAsyncInterno(
          id,
          (l) => l.copyWith(
            aberta: novaAberta,
            agendamento: novoAgendamento ?? l.agendamento,
            itensLoja: mudouItens ? novosItens : l.itensLoja,
            dadosAtualizadosEm: RelogioRedeService.agora(),
          ),
        );
      }
    }
  }

  List<PedidoProgramado> pedidosProgramadosDoDia(String lojaId, [DateTime? data]) =>
      PdvPedidosProgramadosHelper.pedidosProgramadosDoDia(buscarPorId(lojaId), data);

  Future<void> adicionarPedidoProgramado(String lojaId, PedidoProgramado pedido) =>
      PdvOperacoesPedidosHelper.adicionarPedidoProgramado(
        lojaId: lojaId,
        pedido: pedido,
        mutarLojaAsync: mutarLojaAsyncInterno,
        verificarEGerar: verificarEGerarPedidosProgramados,
      );

  Future<void> editarItensEObservacaoPedido(
    String lojaId,
    PedidoLoja pedidoAtualizado,
  ) =>
      PdvOperacoesPedidosHelper.editarItensEObservacaoPedido(
        loja: buscarPorId(lojaId),
        lojaId: lojaId,
        pedidoAtualizado: pedidoAtualizado,
        salvarEAtualizar: salvarEAtualizarInterno,
      );

  Future<void> atualizarPedidoProgramado(String lojaId, PedidoProgramado pedido) =>
      PdvOperacoesPedidosHelper.atualizarPedidoProgramado(
        loja: buscarPorId(lojaId),
        pedido: pedido,
        salvarEAtualizar: salvarEAtualizarInterno,
        verificarEGerar: verificarEGerarPedidosProgramados,
      );

  Future<void> removerPedidoProgramado(String lojaId, String pedidoId) =>
      PdvOperacoesPedidosHelper.removerPedidoProgramado(
        loja: buscarPorId(lojaId),
        pedidoId: pedidoId,
        salvarEAtualizar: salvarEAtualizarInterno,
      );

  Future<void> alternarAtivoPedidoProgramado(String lojaId, String pedidoId) =>
      PdvOperacoesPedidosHelper.alternarAtivoPedidoProgramado(
        loja: buscarPorId(lojaId),
        pedidoId: pedidoId,
        salvarEAtualizar: salvarEAtualizarInterno,
        verificarEGerar: verificarEGerarPedidosProgramados,
      );

  Future<bool> verificarEGerarPedidosProgramados(String lojaId) =>
      PdvOperacoesPedidosHelper.verificarEGerarPedidosProgramados(
        loja: buscarPorId(lojaId),
        salvarEAtualizar: salvarEAtualizarInterno,
      );
}
