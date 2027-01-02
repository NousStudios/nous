import 'dart:io';

import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_pedidos_e_turnos.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/handlers/autorizador_loja_balcao.dart';
import 'package:nous/src/features/pdv/services/rede_local/helpers/delta_loja_helper.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Helper para reconciliação de turnos fechados e registro de ações de auditoria
/// originadas de operações PDV recebidas pela rede local.
class RoteadorReconciliacaoEAcoesHttpHelper {
  RoteadorReconciliacaoEAcoesHttpHelper._();

  static Future<void> reconciliarTurnosFechadosSeNecessario({
    required ServidorRedeLocal servidor,
    required String lojaId,
    required PedidoLoja pedido,
  }) async {
    final pdv = servidor.pdvProvider;
    if (pdv == null) return;
    if (pedido.status == StatusPedido.novo) {
      return;
    }
    final loja = pdv.buscarPorId(lojaId);
    if (loja == null || loja.turnosCaixa.isEmpty) return;

    final afetados = loja.turnosCaixa.where((t) {
      if (t.excluido || t.aberto || t.dataFechamento == null) return false;
      return !pedido.dataHora.isBefore(t.dataAbertura) &&
          !pedido.dataHora.isAfter(t.dataFechamento!);
    }).toList();
    if (afetados.isEmpty) return;

    var minAbertura = afetados.first.dataAbertura;
    var maxFechamento = afetados.first.dataFechamento!;
    for (final t in afetados.skip(1)) {
      if (t.dataAbertura.isBefore(minAbertura)) minAbertura = t.dataAbertura;
      if (t.dataFechamento!.isAfter(maxFechamento)) {
        maxFechamento = t.dataFechamento!;
      }
    }
    final pedidosBancoPeriodo = await LojasService.carregarPedidosPaginados(
      lojaId: lojaId,
      limite: null,
      dataInicio: minAbertura,
      dataFim: maxFechamento,
    );

    var houveAlteracao = false;
    await pdv.mutarLojaAsyncInterno(lojaId, (l) {
      final mapaPedidos = <String, PedidoLoja>{
        for (final p in pedidosBancoPeriodo) p.id: p,
      };
      for (final p in l.pedidosLoja) {
        final ant = mapaPedidos[p.id];
        mapaPedidos[p.id] = ant == null
            ? p
            : ConsolidadorPedidosETurnos.mesclarDoisPedidos(ant, p);
      }
      final antAtual = mapaPedidos[pedido.id];
      mapaPedidos[pedido.id] = antAtual == null
          ? pedido
          : ConsolidadorPedidosETurnos.mesclarDoisPedidos(antAtual, pedido);

      final todosPedidosJanela = mapaPedidos.values.toList();
      var mudou = false;
      final novosTurnos = l.turnosCaixa.map((t) {
        if (t.excluido || t.aberto || t.dataFechamento == null) return t;
        if (pedido.dataHora.isBefore(t.dataAbertura) ||
            pedido.dataHora.isAfter(t.dataFechamento!)) {
          return t;
        }
        final rec = ConsolidadorPedidosETurnos.reconciliarTurnoComPedidos(
          t,
          todosPedidosJanela,
        );
        if (!identical(rec, t)) {
          mudou = true;
          return rec;
        }
        return t;
      }).toList();
      houveAlteracao = mudou;
      return mudou ? l.copyWith(turnosCaixa: novosTurnos) : null;
    });
    if (!houveAlteracao) return;
    final lojaAtualizada = pdv.buscarPorId(lojaId);
    if (lojaAtualizada != null) {
      servidor.notificarTodos({
        'tipo': 'loja_atualizada',
        'loja': DeltaLojaHelper.compactarParaRede(lojaAtualizada).toJson(),
        'ehLojaAtivaServidor': servidor.lojaAtiva?.id == lojaAtualizada.id,
      });
    }
  }

  static Future<void> registrarAcaoPedidoRede({
    required ServidorRedeLocal servidor,
    required HttpRequest request,
    required String lojaId,
    required PedidoLoja pedido,
    required bool ehNovo,
  }) async {
    final pdv = servidor.pdvProvider;
    if (pdv == null) return;
    final loja = pdv.buscarPorId(lojaId);
    if (loja == null) return;
    final tsPedido = pedido.atualizadaEm?.millisecondsSinceEpoch ?? 0;
    final idAcao =
        'acao_rede_ped_${pedido.id}_${pedido.status.name}_${pedido.excluido}_$tsPedido';
    if (loja.acoes.any((a) => a.id == idAcao)) return;
    final cpfAutor = AutorizadorLojaBalcao.extrairCpfRemetente(request) ?? '';
    final membroAutor = cpfAutor.isNotEmpty
        ? loja.membros
            .where((m) => m.cpf.replaceAll(RegExp(r'\D'), '') == cpfAutor)
            .firstOrNull
        : null;
    final nomeAutor = membroAutor != null && membroAutor.nome.isNotEmpty
        ? membroAutor.nome
        : (cpfAutor.isNotEmpty ? 'Terminal $cpfAutor' : 'Terminal Rede');
    final tipo = pedido.excluido
        ? TipoAcao.pedidoExcluido
        : (ehNovo
            ? TipoAcao.novaVenda
            : switch (pedido.status) {
                StatusPedido.aceito => TipoAcao.pedidoAceito,
                StatusPedido.concluido => TipoAcao.pedidoConcluido,
                StatusPedido.cancelado => TipoAcao.pedidoCancelado,
                _ => TipoAcao.dadosLojaAtualizados,
              });
    await pdv.mutarLojaAsyncInterno(lojaId, (l) {
      if (l.acoes.any((a) => a.id == idAcao)) return null;
      final acao = RegistroAcao.criarEncadeada(
        id: idAcao,
        tipo: tipo,
        descricao:
            'Rede: pedido #${pedido.numero} (${pedido.status.name}) - ${pedido.clienteNome}',
        cpfAutor: cpfAutor,
        nomeAutor: nomeAutor,
        emailAutor: '',
        acoesExistentes: l.acoes,
      );
      return l.copyWith(acoes: [acao, ...l.acoes]);
    });
  }

  static Future<void> registrarAcaoMovimentoRede({
    required ServidorRedeLocal servidor,
    required HttpRequest request,
    required String lojaId,
    required MovimentoEstoque mov,
  }) async {
    final pdv = servidor.pdvProvider;
    if (pdv == null) return;
    final loja = pdv.buscarPorId(lojaId);
    if (loja == null) return;
    final idAcao = 'acao_rede_mov_${mov.id}';
    if (loja.acoes.any((a) => a.id == idAcao)) return;
    final cpfAutor = AutorizadorLojaBalcao.extrairCpfRemetente(request) ?? '';
    await pdv.mutarLojaAsyncInterno(lojaId, (l) {
      if (l.acoes.any((a) => a.id == idAcao)) return null;
      final acao = RegistroAcao.criarEncadeada(
        id: idAcao,
        tipo: TipoAcao.movimentoEstoqueRegistrado,
        descricao:
            'Rede: movimento de estoque (${mov.tipo.name}, qtd ${mov.quantidade})',
        cpfAutor: cpfAutor,
        nomeAutor: cpfAutor.isNotEmpty ? 'Terminal $cpfAutor' : 'Terminal Rede',
        emailAutor: '',
        acoesExistentes: l.acoes,
      );
      return l.copyWith(acoes: [acao, ...l.acoes]);
    });
  }
}
