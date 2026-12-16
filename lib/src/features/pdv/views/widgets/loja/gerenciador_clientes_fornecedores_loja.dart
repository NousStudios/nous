import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/features/auth/providers/auth_provider.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/fornecedor.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/models/turno_caixa.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/loja/consolidador/consolidador_pedidos_e_turnos.dart';
import 'package:nous/src/features/pdv/services/lojas_service.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';

class GerenciadorClientesFornecedoresLoja {
  final BuildContext Function() obterContext;
  final bool Function() estaMontado;
  final String lojaId;
  final List<Cliente> Function() obterClientes;
  final List<Fornecedor> Function() obterFornecedores;
  final List<PedidoLoja> Function() obterPedidos;
  final String Function() obterCpfLogado;
  final String Function() obterNomeLogado;
  final bool Function() podeEditarAbaLoja;
  final VoidCallback avisarSemPermissao;
  final void Function(void Function()) setState;
  final FutureOr<void> Function() persistirListasLoja;
  final void Function(TipoAcao tipo, String descricao) registrarAcao;
  final String Function(double valor) formatarValor;

  const GerenciadorClientesFornecedoresLoja({
    required this.obterContext,
    required this.estaMontado,
    required this.lojaId,
    required this.obterClientes,
    required this.obterFornecedores,
    required this.obterPedidos,
    required this.obterCpfLogado,
    required this.obterNomeLogado,
    required this.podeEditarAbaLoja,
    required this.avisarSemPermissao,
    required this.setState,
    required this.persistirListasLoja,
    required this.registrarAcao,
    required this.formatarValor,
  });

  void salvarCliente(Cliente cliente) {
    final clientes = obterClientes();
    final existia = clientes.any((c) => c.id == cliente.id);
    final clienteAtualizado = cliente.copyWith(
      atualizadaEm: RelogioRedeService.agora().toUtc(),
      excluido: false,
    );

    setState(() {
      final indice = clientes.indexWhere((c) => c.id == cliente.id);
      if (indice == -1) {
        clientes.add(clienteAtualizado);
      } else {
        clientes[indice] = clienteAtualizado;
      }
    });
    persistirListasLoja();

    final context = obterContext();
    final cpfDigitos = obterCpfLogado().replaceAll(RegExp(r'[^0-9]'), '');
    final clienteDigitos = cliente.cnpj.replaceAll(RegExp(r'[^0-9]'), '');
    if (cpfDigitos.isNotEmpty &&
        cpfDigitos == clienteDigitos &&
        cliente.foto.isNotEmpty) {
      context.read<AuthProvider>().atualizarFoto(cliente.foto);
    }

    registrarAcao(
      existia ? TipoAcao.clienteAtualizado : TipoAcao.clienteCriado,
      existia
          ? 'Cliente "${cliente.nome}" atualizado'
          : 'Cliente "${cliente.nome}" cadastrado',
    );
  }

  Future<void> pagarCliente(
    String clienteId,
    double valor,
    String formaPagamento, {
    String comentario = '',
  }) async {
    final clientes = obterClientes();
    final indiceCliente = clientes.indexWhere((c) => c.id == clienteId);
    final nomeCliente =
        indiceCliente == -1 ? '' : clientes[indiceCliente].nome;

    // Garante que dívidas antigas fora da janela de memória RAM (SQLite local e balcão remoto)
    // também sejam incluídas e mescladas sem perder abates mais novos.
    final doBancoCliente = await LojasService.carregarPedidosPorCliente(
      lojaId: lojaId,
      clienteId: clienteId,
      clienteNome: nomeCliente,
    );
    final List<PedidoLoja> extrasRemotos;
    final ctx = obterContext();
    if (ctx.mounted && ClienteRedeLocal().conectado) {
      extrasRemotos = await ctx.read<PdvProvider>().obterHistoricoPedidosCliente(
            lojaId: lojaId,
            clienteId: clienteId,
            clienteNome: nomeCliente,
          );
    } else {
      extrasRemotos = const [];
    }

    final pedidos = obterPedidos();
    final indicePorId = <String, int>{
      for (var i = 0; i < pedidos.length; i++) pedidos[i].id: i,
    };
    for (final pExtra in [...doBancoCliente, ...extrasRemotos]) {
      final idxExistente = indicePorId[pExtra.id];
      if (idxExistente != null) {
        pedidos[idxExistente] = ConsolidadorPedidosETurnos.mesclarDoisPedidos(
          pedidos[idxExistente],
          pExtra,
        );
      } else if (pExtra.aPrazoEmAberto) {
        indicePorId[pExtra.id] = pedidos.length;
        pedidos.add(pExtra);
      }
    }

    final anterioresPorId = <String, PedidoLoja>{
      for (final p in pedidos) p.id: p,
    };

    final atualizados = aplicarPagamentoAPrazo(
      pedidos,
      clienteId,
      valor,
      clienteNome: nomeCliente.isNotEmpty ? nomeCliente : null,
      formaPagamento: formaPagamento,
      autorCpf: obterCpfLogado(),
      autorNome: obterNomeLogado(),
      comentario: comentario,
    );
    setState(() {
      pedidos
        ..clear()
        ..addAll(atualizados);
    });

    // Persiste primeiro os pedidos abatidos antes de mutar o turno de caixa,
    // evitando que o suprimento assíncrono sobrescreva a lista antiga de pedidos.
    await persistirListasLoja();

    final context = obterContext();
    if (PedidoLoja.mesmaFormaPagamento(formaPagamento, 'Dinheiro') &&
        context.mounted) {
      final pdv = context.read<PdvProvider>();
      if (pdv.turnoCaixaAberto(lojaId) != null) {
        await pdv.registrarMovimentoCaixa(
          lojaId,
          tipo: TipoMovimentoCaixa.suprimento,
          valor: valor,
          motivo: 'Recebimento de fiado - $nomeCliente',
          cpf: obterCpfLogado(),
          nome: obterNomeLogado(),
        );
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pagamento abatido na ficha. Caixa fechado: o valor não foi lançado como suprimento no turno.',
            ),
            duration: Duration(seconds: 4),
          ),
        );
      }
    }

    final enviosRede = <Future<bool>>[];
    for (final p in atualizados) {
      final anterior = anterioresPorId[p.id];
      if (anterior != null &&
          (anterior.quitado != p.quitado ||
              (anterior.valorPago - p.valorPago).abs() > 0.001)) {
        if (ServidorRedeLocal().ativo) {
          ServidorRedeLocal().notificarTodos({
            'tipo': 'pedido_atualizado',
            'lojaId': lojaId,
            'pedido': p.toJson(),
          });
        } else {
          // Envia via REST ou enfileira automaticamente no OutboxPdvService se offline
          enviosRede.add(ClienteRedeLocal().enviarPedido(p));
        }
      }
    }
    if (enviosRede.isNotEmpty) {
      await Future.wait(enviosRede);
    }

    final obsAcao = comentario.trim().isNotEmpty
        ? ' • Obs: "${comentario.trim()}"'
        : '';
    registrarAcao(
      TipoAcao.pagamentoPrazoRecebido,
      'Pagamento à prazo recebido ($formaPagamento) de "$nomeCliente" '
          '(${formatarValor(valor)})$obsAcao',
    );
  }

  void excluirCliente(String clienteId) {
    final clientes = obterClientes();
    final indice = clientes.indexWhere((c) => c.id == clienteId);
    final clienteAlvo = indice == -1 ? null : clientes[indice];
    final nome = clienteAlvo?.nome ?? '';

    setState(() => clientes.removeWhere((c) => c.id == clienteId));
    if (clienteAlvo != null) {
      unawaited(LojasService.gravarTombstoneCliente(lojaId, clienteAlvo));
    }
    persistirListasLoja();

    registrarAcao(
      TipoAcao.clienteExcluido,
      'Cliente "$nome" excluído',
    );
  }

  void salvarFornecedor(Fornecedor fornecedor) {
    if (!podeEditarAbaLoja()) {
      avisarSemPermissao();
      return;
    }

    final fornecedorCarimbado = fornecedor.copyWith(
      atualizadaEm: RelogioRedeService.agora().toUtc(),
    );
    final fornecedores = obterFornecedores();
    final existia = fornecedores.any((f) => f.id == fornecedorCarimbado.id);

    setState(() {
      final indice =
          fornecedores.indexWhere((f) => f.id == fornecedorCarimbado.id);
      if (indice == -1) {
        fornecedores.add(fornecedorCarimbado);
      } else {
        fornecedores[indice] = fornecedorCarimbado;
      }
    });
    persistirListasLoja();

    registrarAcao(
      TipoAcao.dadosLojaAtualizados,
      existia
          ? 'Fornecedor "${fornecedor.nome}" atualizado'
          : 'Fornecedor "${fornecedor.nome}" cadastrado',
    );
  }

  void excluirFornecedor(String fornecedorId) {
    if (!podeEditarAbaLoja()) {
      avisarSemPermissao();
      return;
    }

    final fornecedores = obterFornecedores();
    final indice = fornecedores.indexWhere((f) => f.id == fornecedorId);
    final nome = indice == -1 ? '' : fornecedores[indice].nome;

    final agoraUtc = RelogioRedeService.agora().toUtc();
    setState(() {
      if (indice != -1) {
        fornecedores[indice] = fornecedores[indice].copyWith(
          excluido: true,
          atualizadaEm: agoraUtc,
        );
      }
    });
    persistirListasLoja();

    registrarAcao(
      TipoAcao.dadosLojaAtualizados,
      'Fornecedor "$nome" excluído',
    );
  }
}
