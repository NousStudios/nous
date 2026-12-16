import 'dart:async';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pagamento_funcionario.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/services/loja/movimentos_repositorio_loja.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

/// Helper especialista para operações de estoque, pagamentos a funcionários e transações financeiras.
class PdvEstoqueFinanceiroHelper {
  static Loja resetarTransacoes(
    Loja loja, {
    String autorCpf = '',
    String autorNome = '',
    String autorEmail = '',
    Map<String, double>? saldosCompletos,
  }) {
    final novaAcao = RegistroAcao.criarEncadeada(
      dataHora: DateTime.now(),
      tipo: TipoAcao.transacoesResetadas,
      descricao:
          'Registros de transações da loja (vendas, caixas e pagamentos) resetados.',
      cpfAutor: autorCpf,
      nomeAutor: autorNome,
      emailAutor: autorEmail,
      acoesExistentes: loja.acoes,
    );

    // Consolidar saldo de estoque de cada item com custo financeiro zero,
    // preservando rigorosamente a contagem física atual de produtos (priorizando histórico completo do SQLite).
    final saldosPorItem = <String, double>{};
    if (saldosCompletos != null && saldosCompletos.isNotEmpty) {
      saldosPorItem.addAll(saldosCompletos);
    } else {
      for (final m in loja.movimentosEstoque) {
        if (m.excluido) continue;
        saldosPorItem[m.itemId] =
            (saldosPorItem[m.itemId] ?? 0.0) + m.quantidadeComSinal;
      }
    }

    final agora = RelogioRedeService.agora();
    final novosMovimentosEstoque = <MovimentoEstoque>[];
    saldosPorItem.forEach((itemId, saldo) {
      if (saldo != 0.0) {
        novosMovimentosEstoque.add(
          MovimentoEstoque(
            id: '${agora.millisecondsSinceEpoch}_$itemId',
            itemId: itemId,
            tipo: saldo >= 0
                ? TipoMovimentoEstoque.entrada
                : TipoMovimentoEstoque.saida,
            quantidade: saldo.abs(),
            custoUnitario: 0.0,
            dataHora: agora,
            atualizadaEm: agora.toUtc(),
            motivo: 'Saldo preservado pós-reset financeiro',
            cpfAutor: autorCpf,
            nomeAutor: autorNome,
            categoria: CategoriaMovimentoEstoque.ajuste,
          ),
        );
      }
    });

    return loja.copyWith(
      pedidosLoja: const [],
      turnosCaixa: const [],
      pagamentosFuncionarios: const [],
      gastosDiarios: const [],
      movimentosEstoque: novosMovimentosEstoque,
      acoes: [novaAcao, ...loja.acoes],
    );
  }

  static ({Loja loja, PedidoLoja? pedidoQuitado, double valorQuitado})? quitarPedido(
    Loja loja,
    String pedidoId, {
    String formaRecebimento = 'Dinheiro',
    String autorCpf = '',
    String autorNome = '',
    String comentario = '',
    PedidoLoja? pedidoFallback,
  }) {
    final pedidos = List<PedidoLoja>.from(loja.pedidosLoja);
    final idxPed = pedidos.indexWhere((p) => p.id == pedidoId);
    if (idxPed == -1 && pedidoFallback == null) return null;
    final pedido = idxPed != -1 ? pedidos[idxPed] : pedidoFallback!;
    final valorQuitado = pedido.valorRestante;
    final agora = DateTime.now();
    final atualizadaEmUtc = RelogioRedeService.agora().toUtc();

    final novosPagamentosFiado = List<PagamentoFiado>.from(pedido.pagamentosFiado);
    if (valorQuitado > 0.005) {
      novosPagamentosFiado.add(
        PagamentoFiado(
          id: 'pgto_${pedido.id}_${agora.microsecondsSinceEpoch}',
          dataHora: agora,
          valor: valorQuitado,
          formaPagamento: formaRecebimento,
          autorCpf: autorCpf,
          autorNome: autorNome,
          comentario: comentario,
        ),
      );
    }

    final pedidoAtualizado = pedido.copyWith(
      quitado: true,
      valorPago: pedido.valor,
      pagamentosFiado: novosPagamentosFiado,
      atualizadaEm: atualizadaEmUtc,
    );
    if (idxPed != -1) {
      pedidos[idxPed] = pedidoAtualizado;
    } else {
      pedidos.insert(0, pedidoAtualizado);
    }

    final atualizada = loja.copyWith(pedidosLoja: pedidos);
    return (
      loja: atualizada,
      pedidoQuitado: pedidoAtualizado,
      valorQuitado: valorQuitado,
    );
  }

  static Loja adicionarMovimentoEstoque(
    Loja loja,
    MovimentoEstoque movimento,
  ) {
    final atual = loja.movimentosEstoque;
    var itensLoja = loja.itensLoja;
    if (movimento.ehEntrada && movimento.custoUnitario > 0) {
      final idxItem = itensLoja.indexWhere((i) => i.id == movimento.itemId);
      if (idxItem != -1) {
        final itemAtual = itensLoja[idxItem];
        final novoCusto =
            movimento.custoUnitario.toStringAsFixed(2).replaceAll('.', ',');
        if (itemAtual.precoCusto != novoCusto) {
          final novosItens = List<ItemLoja>.from(itensLoja);
          novosItens[idxItem] = itemAtual.copyWith(precoCusto: novoCusto);
          itensLoja = novosItens;
        }
      }
    }
    return loja.copyWith(
      movimentosEstoque: [movimento, ...atual],
      itensLoja: itensLoja,
    );
  }

  static Loja removerMovimentoEstoque(Loja loja, String movimentoId) {
    final atual = loja.movimentosEstoque;
    return loja.copyWith(
      movimentosEstoque: atual.where((m) => m.id != movimentoId).toList(),
    );
  }

  static Loja adicionarPagamentoFuncionario(
    Loja loja,
    PagamentoFuncionario pagamento,
  ) {
    final atual = loja.pagamentosFuncionarios;
    return loja.copyWith(
      pagamentosFuncionarios: [pagamento, ...atual],
    );
  }

  static Loja removerPagamentoFuncionario(Loja loja, String pagamentoId) {
    final atual = loja.pagamentosFuncionarios;
    return loja.copyWith(
      pagamentosFuncionarios:
          atual.where((p) => p.id != pagamentoId).toList(),
    );
  }

  static Future<void> executarResetTransacoes({
    required Loja loja,
    required String autorCpf,
    required String autorNome,
    required String autorEmail,
    required Future<void> Function(Loja) salvarEAtualizar,
  }) async {
    final saldosCompletos =
        await MovimentosRepositorioLoja.calcularMapaSaldosPorLoja(loja.id);
    final atualizada = resetarTransacoes(
      loja,
      autorCpf: autorCpf,
      autorNome: autorNome,
      autorEmail: autorEmail,
      saldosCompletos: saldosCompletos,
    );
    await LojasService.limparTransacoesBancoLoja(loja.id);
    await salvarEAtualizar(atualizada);
  }

  static Future<bool> executarQuitarPedido({
    required Loja loja,
    required String pedidoId,
    required String formaRecebimento,
    required String autorCpf,
    required String autorNome,
    required String autorEmail,
    String comentario = '',
    PedidoLoja? pedidoFallback,
    required FutureOr<void> Function(Loja) salvarEAtualizar,
    required FutureOr<void> Function(double valor, String motivo)
        registrarSuprimentoCaixa,
    required void Function(RegistroAcao acao) registrarAcao,
  }) async {
    final res = quitarPedido(
      loja,
      pedidoId,
      formaRecebimento: formaRecebimento,
      autorCpf: autorCpf,
      autorNome: autorNome,
      comentario: comentario,
      pedidoFallback: pedidoFallback,
    );
    if (res == null) return false;

    final salvamento = salvarEAtualizar(res.loja);
    if (salvamento is Future) {
      await salvamento;
    }

    if (PedidoLoja.mesmaFormaPagamento(formaRecebimento, 'Dinheiro') &&
        res.valorQuitado > 0) {
      final suprimento = registrarSuprimentoCaixa(
        res.valorQuitado,
        'Recebimento de prazo - Pedido #${res.pedidoQuitado?.numero}',
      );
      if (suprimento is Future) {
        await suprimento;
      }
    }

    final pedidoQuitado = res.pedidoQuitado;
    if (pedidoQuitado != null) {
      if (ServidorRedeLocal().ativo) {
        ServidorRedeLocal().notificarTodos({
          'tipo': 'pedido_atualizado',
          'lojaId': res.loja.id,
          'pedido': pedidoQuitado.toJson(),
        });
      } else {
        ClienteRedeLocal().enviarPedido(pedidoQuitado);
      }
    }

    final obsAcao = comentario.trim().isNotEmpty
        ? ' • Obs: "${comentario.trim()}"'
        : '';
    registrarAcao(
      RegistroAcao.criarEncadeada(
        dataHora: RelogioRedeService.agora(),
        tipo: TipoAcao.pagamentoPrazoRecebido,
        descricao:
            'Pedido #${res.pedidoQuitado?.numero} quitado ($formaRecebimento) - R\$ ${res.valorQuitado.toStringAsFixed(2).replaceAll('.', ',')}$obsAcao',
        cpfAutor: autorCpf,
        nomeAutor: autorNome,
        emailAutor: autorEmail,
        acoesExistentes: loja.acoes,
      ),
    );
    return true;
  }
}
