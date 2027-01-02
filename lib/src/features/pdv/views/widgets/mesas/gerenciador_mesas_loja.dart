import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/services/gerador_id.dart';
import 'package:nous/src/core/services/relogio_rede_service.dart';
import 'package:nous/src/core/utils/texto_utils.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';
import 'package:nous/src/features/pdv/models/grupo_componentes_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/mesa_loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/models/registro_acao.dart';
import 'package:nous/src/features/pdv/providers/pdv_provider.dart';
import 'package:nous/src/features/pdv/services/estoque_baixa_service.dart';
import 'package:nous/src/features/pdv/services/impressao_service.dart';
import 'package:nous/src/features/pdv/services/servico_finalizacao_venda.dart';
import 'package:nous/src/features/pdv/services/rede_local/cliente_rede_local.dart';
import 'package:nous/src/features/pdv/services/rede_local/servidor_rede_local.dart';
import 'package:nous/src/features/pdv/views/widgets/baixa_estoque_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/mesas/comanda_mesa_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/mesas/criar_mesa_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/mesas/fechar_conta_mesa_dialog.dart';
import 'package:nous/src/features/pdv/views/widgets/venda_concluida_dialog.dart';

/// Controlador desacoplado responsável pela gestão de mesas, comandas,
/// transferências e fechamento de contas do salão no PDV.
class GerenciadorMesasLoja {
  final BuildContext Function() obterContext;
  final String lojaId;
  final List<MesaLoja> Function() obterMesas;
  final List<CategoriaLoja> Function() obterCategorias;
  final List<ItemLoja> Function() obterItens;
  final List<GrupoComponentesLoja> Function() obterGrupos;
  final List<Cliente> Function() obterClientes;
  final List<PedidoLoja> Function() obterPedidos;
  final List<MovimentoEstoque> Function() obterMovimentos;
  final String Function() obterCpfLogado;
  final String Function() obterNomeLogado;
  final void Function(void Function()) setState;
  final void Function() aoPersistir;
  final void Function(TipoAcao tipo, String descricao) registrarAcao;
  final void Function(Cliente novoCliente) salvarCliente;
  final bool Function() estaMontado;
  final Future<bool> Function({required String titulo, required String mensagem}) confirmarExclusao;
  final String Function(int numero) formatarNumeroPedido;
  final String Function(double valor) formatarValor;
  final String Function(double qtd) formatarQuantidade;

  GerenciadorMesasLoja({
    required this.obterContext,
    required this.estaMontado,
    required this.lojaId,
    required this.obterMesas,
    required this.obterCategorias,
    required this.obterItens,
    required this.obterGrupos,
    required this.obterClientes,
    required this.obterPedidos,
    required this.obterMovimentos,
    required this.obterCpfLogado,
    required this.obterNomeLogado,
    required this.setState,
    required this.aoPersistir,
    required this.registrarAcao,
    required this.salvarCliente,
    required this.confirmarExclusao,
    required this.formatarNumeroPedido,
    required this.formatarValor,
    required this.formatarQuantidade,
  });

  void _despacharMesaRede(MesaLoja mesa) {
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos({
        'tipo': 'mesa_atualizada',
        'lojaId': lojaId,
        'mesa': mesa.toJson(),
      });
    } else {
      ClienteRedeLocal().enviarMesa(mesa, lojaId: lojaId);
    }
  }

  String _rotuloUnidadeCurto(UnidadeItemLoja u) {
    switch (u) {
      case UnidadeItemLoja.un:
        return 'un';
      case UnidadeItemLoja.g:
        return 'g';
      case UnidadeItemLoja.ml:
        return 'ml';
    }
  }

  String _montarComandaMesa({
    required MesaLoja mesa,
    required List<ItemVendido> itensVendidos,
    required ResultadoFechamentoMesa resultado,
    required String clienteNomeFinal,
  }) {
    final buf = StringBuffer()
      ..writeln('Mesa: ${mesa.numero}')
      ..writeln('Cliente: $clienteNomeFinal');
    if (mesa.atendenteNome.isNotEmpty) {
      buf.writeln('Atendente: ${mesa.atendenteNome}');
    }
    buf.writeln('--- Itens ---');
    for (final item in itensVendidos) {
      buf.writeln(
        '${item.quantidade}x ${item.nomeExibicao} - ${formatarValor(item.subtotal)}',
      );
    }
    if (resultado.desconto > 0.005) {
      buf.writeln('Desconto: -${formatarValor(resultado.desconto)}');
    }
    if (resultado.acrescimo > 0.005) {
      buf.writeln('Acréscimo: +${formatarValor(resultado.acrescimo)}');
    }
    buf.writeln('Total: ${formatarValor(resultado.valorFinal)}');
    if (resultado.pagamentos.length > 1) {
      final resumoPag = resultado.pagamentos
          .map((p) => '${p.forma} (${formatarValor(p.valor)})')
          .join(' + ');
      buf.writeln('Pagamento: $resumoPag');
    } else {
      buf.writeln('Pagamento: ${resultado.formaPagamento}');
    }
    if (resultado.troco > 0.005) {
      buf.writeln('Troco: ${formatarValor(resultado.troco)}');
    }
    return buf.toString().trim();
  }

  void abrirComandaMesa(MesaLoja mesa) {
    final context = obterContext();
    final mesas = obterMesas();
    final indice = mesas.indexWhere((m) => m.id == mesa.id);
    if (indice == -1) return;

    final categorias = obterCategorias();
    final itens = obterItens();
    final grupos = obterGrupos();
    final cpfLogado = obterCpfLogado();
    final nomeLogado = obterNomeLogado();

    ComandaMesaDialog.mostrar(
      context,
      theme: ThemeController.currentTheme.value,
      mesa: mesas[indice],
      categoriasDisponiveis: categorias,
      itensDisponiveis: itens,
      gruposDisponiveis: grupos,
      todasMesas: mesas.where((m) => !m.excluido).toList(),
      autorCpf: cpfLogado,
      autorNome: nomeLogado,
      aoAtualizarMesa: (mesaAtualizada) {
        final mesasAtuais = obterMesas();
        final idxAtual = mesasAtuais.indexWhere((m) => m.id == mesa.id);
        if (idxAtual == -1) return;
        final anterior = mesasAtuais[idxAtual];
        final statusMudou = anterior.status != mesaAtualizada.status;
        final novosItens = mesaAtualizada.itens.length > anterior.itens.length;
        final itensRemovidos =
            mesaAtualizada.itens.length < anterior.itens.length;
        final itensAnteriores = anterior.itens;

        final mesaComCarimbo = mesaAtualizada.copyWith(
          atualizadaEm: RelogioRedeService.agora().toUtc(),
        );
        setState(() => mesasAtuais[idxAtual] = mesaComCarimbo);
        aoPersistir();
        _despacharMesaRede(mesaComCarimbo);

        if (statusMudou && mesaAtualizada.status == StatusMesa.ocupada) {
          registrarAcao(
            TipoAcao.mesaAberta,
            'Mesa "${mesaAtualizada.numero}" aberta por $nomeLogado'
            '${mesaAtualizada.clienteNome.isNotEmpty ? " (Cliente: ${mesaAtualizada.clienteNome})" : ""}',
          );
        } else if (statusMudou && mesaAtualizada.status == StatusMesa.livre) {
          registrarAcao(
            TipoAcao.mesaLiberada,
            'Mesa "${mesaAtualizada.numero}" liberada por $nomeLogado',
          );
        } else if (novosItens) {
          final ultimoItem = mesaAtualizada.itens.last;
          registrarAcao(
            TipoAcao.itemAdicionadoMesa,
            'Adicionado ${ultimoItem.item.quantidade}x "${ultimoItem.item.nomeItem}" na Mesa "${mesaAtualizada.numero}" por ${ultimoItem.autorNome}',
          );
        } else if (itensRemovidos) {
          final atuaisIds = mesaAtualizada.itens.map((i) => i.id).toSet();
          final removidos =
              itensAnteriores.where((i) => !atuaisIds.contains(i.id)).toList();
          final itemRemovido = removidos.isNotEmpty ? removidos.first : null;
          final descricao = itemRemovido != null
              ? '${itemRemovido.item.quantidade}x "${itemRemovido.item.nomeItem}"'
              : 'item';
          registrarAcao(
            TipoAcao.itemRemovidoMesa,
            'Removido $descricao da Mesa "${mesaAtualizada.numero}" por $nomeLogado',
          );
        }
      },
      aoFecharConta: (mesaParaFechar) {
        fecharContaMesa(mesaParaFechar);
      },
      aoImprimirConferencia: (mesaConferencia) {
        final lojaAtual =
            context.read<PdvProvider>().buscarPorId(lojaId);
        ImpressaoService.imprimirConferenciaMesa(
          config: lojaAtual?.configuracoesImpressora ??
              const ConfiguracoesImpressora(),
          mesa: mesaConferencia,
          nomeLoja: lojaAtual?.nome ?? 'Restaurante',
        );
      },
      aoTransferirMesa: (mesaOrigem, mesaDestino) {
        transferirMesa(mesaOrigem, mesaDestino);
      },
      aoEditarMesa: () {
        editarMesa(mesa);
      },
    );
  }

  void transferirMesa(MesaLoja origem, MesaLoja destino) {
    final context = obterContext();
    final mesas = obterMesas();
    final idxOrigem = mesas.indexWhere((m) => m.id == origem.id);
    final idxDestino = mesas.indexWhere((m) => m.id == destino.id);
    if (idxOrigem == -1 || idxDestino == -1) return;

    final mesaOrigem = mesas[idxOrigem];
    final mesaDestino = mesas[idxDestino];
    final nomeLogado = obterNomeLogado();

    final agoraRede = RelogioRedeService.agora();
    final agoraUtc = agoraRede.toUtc();

    if (mesaDestino.status == StatusMesa.livre) {
      final destinoAtualizada = mesaDestino.copyWith(
        status: StatusMesa.ocupada,
        clienteNome: mesaOrigem.clienteNome,
        atendenteCpf: mesaOrigem.atendenteCpf,
        atendenteNome: mesaOrigem.atendenteNome,
        dataHoraAbertura: mesaOrigem.dataHoraAbertura ?? agoraRede,
        itens: List.of(mesaOrigem.itens),
        observacoes: mesaOrigem.observacoes,
        atualizadaEm: agoraUtc,
      );
      final origemLiberada = mesaOrigem.copyWith(
        status: StatusMesa.livre,
        clienteNome: '',
        atendenteCpf: '',
        atendenteNome: '',
        dataHoraAbertura: null,
        itens: const [],
        observacoes: '',
        atualizadaEm: agoraUtc,
      );

      setState(() {
        mesas[idxDestino] = destinoAtualizada;
        mesas[idxOrigem] = origemLiberada;
      });
      aoPersistir();
      _despacharMesaRede(destinoAtualizada);
      _despacharMesaRede(origemLiberada);

      registrarAcao(
        TipoAcao.mesaTransferida,
        'Comanda da Mesa "${origem.numero}" transferida para a Mesa "${destino.numero}" por $nomeLogado',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Comanda da Mesa ${origem.numero} transferida com sucesso para a Mesa ${destino.numero}!',
          ),
        ),
      );
    } else {
      final clienteFinal = mesaDestino.clienteNome.isNotEmpty
          ? mesaDestino.clienteNome
          : mesaOrigem.clienteNome;
      final destinoAtualizada = mesaDestino.copyWith(
        clienteNome: clienteFinal,
        itens: [...mesaDestino.itens, ...mesaOrigem.itens],
        atualizadaEm: agoraUtc,
      );
      final origemLiberada = mesaOrigem.copyWith(
        status: StatusMesa.livre,
        clienteNome: '',
        atendenteCpf: '',
        atendenteNome: '',
        dataHoraAbertura: null,
        itens: const [],
        observacoes: '',
        atualizadaEm: agoraUtc,
      );

      setState(() {
        mesas[idxDestino] = destinoAtualizada;
        mesas[idxOrigem] = origemLiberada;
      });
      aoPersistir();
      _despacharMesaRede(destinoAtualizada);
      _despacharMesaRede(origemLiberada);

      registrarAcao(
        TipoAcao.mesaTransferida,
        'Comanda da Mesa "${origem.numero}" unificada à Mesa "${destino.numero}" por $nomeLogado',
      );

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Comanda da Mesa ${origem.numero} unificada à Mesa ${destino.numero}!',
          ),
        ),
      );
    }
  }

  void editarMesa(MesaLoja mesa) {
    final context = obterContext();
    final mesas = obterMesas();
    final indice = mesas.indexWhere((m) => m.id == mesa.id);
    if (indice == -1) return;

    CriarMesaDialog.mostrar(
      context,
      theme: ThemeController.currentTheme.value,
      mesaExistente: mesas[indice],
      aoSalvar: (mesaEditada) {
        final mesasAtuais = obterMesas();
        final idxAtual = mesasAtuais.indexWhere((m) => m.id == mesaEditada.id);
        if (idxAtual == -1) return;
        setState(() => mesasAtuais[idxAtual] = mesaEditada);
        aoPersistir();
        _despacharMesaRede(mesaEditada);
      },
      aoExcluir: mesas[indice].status == StatusMesa.livre
          ? () => confirmarExclusaoMesa(mesa)
          : null,
    );
  }

  Future<void> confirmarExclusaoMesa(MesaLoja mesa) async {
    final confirmou = await confirmarExclusao(
      titulo: 'Excluir Mesa',
      mensagem:
          'Tem certeza que deseja excluir a Mesa "${mesa.numero}"? Essa ação não pode ser desfeita.',
    );
    if (!confirmou || !estaMontado()) return;

    final mesas = obterMesas();
    final idx = mesas.indexWhere((m) => m.id == mesa.id);
    final mesaExcluida = mesa.copyWith(
      excluido: true,
      status: StatusMesa.livre,
      itens: const [],
      atualizadaEm: RelogioRedeService.agora().toUtc(),
    );
    setState(() {
      if (idx != -1) {
        mesas[idx] = mesaExcluida;
      } else {
        mesas.add(mesaExcluida);
      }
    });
    aoPersistir();
    _despacharMesaRede(mesaExcluida);
    registrarAcao(
      TipoAcao.mesaExcluida,
      'Mesa "${mesa.numero}" removida do restaurante',
    );
  }

  Future<void> fecharContaMesa(MesaLoja mesa) async {
    final context = obterContext();
    final mesas = obterMesas();
    final indice = mesas.indexWhere((m) => m.id == mesa.id);
    if (indice == -1 || mesa.itens.isEmpty) return;

    final clientes = obterClientes();
    final resultado = await FecharContaMesaDialog.mostrar(
      context,
      theme: ThemeController.currentTheme.value,
      mesa: mesa,
      clientes: clientes,
      onSalvarCliente: (novoCliente) async {
        salvarCliente(novoCliente);
      },
    );

    if (resultado == null || !context.mounted || !estaMontado()) return;

    final mesasAtuais = obterMesas();
    final indiceAtual = mesasAtuais.indexWhere((m) => m.id == mesa.id);
    if (indiceAtual == -1 || mesasAtuais[indiceAtual].itens.isEmpty) return;
    final mesaAtual = mesasAtuais[indiceAtual];

    final lojaAtual = context.read<PdvProvider>().buscarPorId(lojaId);
    final pedidos = obterPedidos();
    final proximoNumero = pedidos.fold<int>(
          0,
          (maior, p) => p.numero > maior ? p.numero : maior,
        ) +
        1;

    final itensVendidos = mesaAtual.itens.map((i) => i.item).toList();
    final nomesItens = itensVendidos
        .map((i) => '${i.quantidade}x ${i.nomeExibicao}')
        .join(', ');

    final clientesAtualizados = obterClientes();
    Cliente? clienteMesa;
    final nomeParaBuscar = (resultado.clienteNome != null &&
            resultado.clienteNome!.trim().isNotEmpty)
        ? resultado.clienteNome!.trim()
        : mesaAtual.clienteNome.trim();
    if (resultado.clienteId != null && resultado.clienteId!.isNotEmpty) {
      clienteMesa = clientesAtualizados
          .where((c) => c.id == resultado.clienteId)
          .firstOrNull;
    }
    if (clienteMesa == null && nomeParaBuscar.isNotEmpty) {
      final nomeNorm = TextoUtils.normalizarParaBusca(nomeParaBuscar);
      clienteMesa = clientesAtualizados.where((c) {
        return !c.excluido &&
            TextoUtils.normalizarParaBusca(c.nome) == nomeNorm;
      }).firstOrNull;
    }

    final String? clienteIdFinal =
        (resultado.clienteId != null && resultado.clienteId!.isNotEmpty)
            ? resultado.clienteId
            : clienteMesa?.id;
    final clienteNomeFinal = (resultado.clienteNome != null &&
            resultado.clienteNome!.trim().isNotEmpty)
        ? resultado.clienteNome!
        : (mesaAtual.clienteNome.isNotEmpty
            ? mesaAtual.clienteNome
            : 'Mesa ${mesaAtual.numero}');

    final agoraRede = RelogioRedeService.agora();
    final comandaTexto = _montarComandaMesa(
      mesa: mesaAtual,
      itensVendidos: itensVendidos,
      resultado: resultado,
      clienteNomeFinal: clienteNomeFinal,
    );

    final resultadoMontagem = ServicoFinalizacaoVenda.montarPedido(
      idCustomizado: gerarIdUnico(),
      numero: proximoNumero,
      lojaId: lojaId,
      itens: itensVendidos,
      pagamentos: resultado.pagamentos,
      statusInicial: StatusPedido.concluido,
      clienteId: clienteIdFinal,
      clienteNome: clienteNomeFinal,
      produtoNome: nomesItens.isNotEmpty
          ? nomesItens
          : 'Consumo Mesa ${mesaAtual.numero}',
      comanda: comandaTexto,
      comentario:
          'Mesa ${mesaAtual.numero} atendida por ${mesaAtual.atendenteNome}',
      desconto: resultado.desconto,
      acrescimo: resultado.acrescimo,
      valorRecebidoInformado: resultado.valorRecebido,
      trocoInformado: resultado.troco,
      nomeVendedor: lojaAtual?.nome ?? '',
      cnpjVendedor: lojaAtual?.cnpj ?? '',
      agoraCustomizado: agoraRede,
    );
    if (!resultadoMontagem.valido) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ThemeController.currentTheme.value.cardBackgroundColor,
          content: Text(
            resultadoMontagem.erro ?? 'Erro ao fechar conta da mesa.',
            style: ThemeController.currentTheme.value.getTextStyle(
              color: ThemeController.currentTheme.value.dangerColor,
            ),
          ),
        ),
      );
      return;
    }
    final pedido = resultadoMontagem.pedido!;

    final cpfLogado = obterCpfLogado();
    final nomeLogado = obterNomeLogado();
    final itens = obterItens();
    final novosMovimentos = <MovimentoEstoque>[];

    if (resultado.baixarEstoque) {
      final perguntarBaixa = lojaAtual?.perguntarBaixaEstoqueAoVender ?? false;
      if (perguntarBaixa) {
        final movimentosConfirmados = await BaixaEstoqueDialog.mostrar(
          context,
          theme: ThemeController.currentTheme.value,
          itensDisponiveis: itens,
          pedido: pedido,
          cpfAutor: cpfLogado,
          nomeAutor: nomeLogado,
        );
        if (movimentosConfirmados == null || !context.mounted || !estaMontado()) {
          return;
        }
        novosMovimentos.addAll(movimentosConfirmados);
      } else {
        novosMovimentos.addAll(
          EstoqueBaixaService.calcularMovimentosBaixa(
            itensVendidos: itensVendidos,
            itensCadastrados: itens,
            motivo:
                'Consumo Mesa ${mesaAtual.numero} - Pedido #${formatarNumeroPedido(proximoNumero)}',
            cpfAutor: cpfLogado,
            nomeAutor: nomeLogado,
          ),
        );
      }
    }

    final pedidoFinal = await VendaConcluidaDialog.mostrar(
      context,
      theme: ThemeController.currentTheme.value,
      pedido: pedido,
      configuracoesImpressora:
          lojaAtual?.configuracoesImpressora ?? const ConfiguracoesImpressora(),
      cliente: clienteMesa,
    );
    if (pedidoFinal == null || !context.mounted || !estaMontado()) return;

    final mesasFinais = obterMesas();
    final idxFinal = mesasFinais.indexWhere((m) => m.id == mesaAtual.id);
    if (idxFinal == -1) return;

    final agoraFechamentoUtc = RelogioRedeService.agora().toUtc();
    final pedidoEfetivo = pedidoFinal.copyWith(atualizadaEm: agoraFechamentoUtc);
    final mesaLiberada = mesasFinais[idxFinal].copyWith(
      status: StatusMesa.livre,
      itens: const [],
      clienteNome: '',
      atendenteCpf: '',
      atendenteNome: '',
      dataHoraAbertura: null,
      observacoes: '',
      atualizadaEm: agoraFechamentoUtc,
    );

    final movimentosEstoque = obterMovimentos();

    setState(() {
      pedidos.add(pedidoEfetivo);
      movimentosEstoque.addAll(novosMovimentos);
      mesasFinais[idxFinal] = mesaLiberada;
    });

    aoPersistir();

    // Sincronização em Rede Wi-Fi (enfileira na Outbox automaticamente se offline)
    _despacharMesaRede(mesaLiberada);
    if (ServidorRedeLocal().ativo) {
      ServidorRedeLocal().notificarTodos({
        'tipo': 'pedido_adicionado',
        'lojaId': lojaId,
        'pedido': pedidoEfetivo.toJson(),
      });
      for (final m in novosMovimentos) {
        ServidorRedeLocal().notificarTodos({
          'tipo': 'estoque_atualizado',
          'lojaId': lojaId,
          'movimento': m.toJson(),
        });
      }
    } else {
      ClienteRedeLocal().enviarPedido(pedidoEfetivo);
      for (final m in novosMovimentos) {
        ClienteRedeLocal().enviarMovimentoEstoque(m, lojaId: lojaId);
      }
    }

    final resumoFormaAcao = resultado.pagamentos.length > 1
        ? resultado.pagamentos.map((p) => p.forma).join(' + ')
        : resultado.formaPagamento;
    registrarAcao(
      TipoAcao.mesaFechada,
      'Mesa "${mesaAtual.numero}" fechada (${formatarValor(resultado.valorFinal)} via $resumoFormaAcao) por $nomeLogado',
    );
    registrarAcao(
      TipoAcao.novaVenda,
      'Nova venda #${formatarNumeroPedido(proximoNumero)} da Mesa "${mesaAtual.numero}" (${formatarValor(resultado.valorFinal)})',
    );
    registrarAcao(
      TipoAcao.pedidoConcluido,
      'Pedido #${formatarNumeroPedido(proximoNumero)} concluído (${formatarValor(resultado.valorFinal)})',
    );

    for (final mov in novosMovimentos) {
      final itemMov = itens.where((i) => i.id == mov.itemId).firstOrNull;
      final nomeItemMov = itemMov?.nome ?? 'Item';
      final unMov = itemMov != null
          ? ' ${_rotuloUnidadeCurto(itemMov.unidadeBase)}'
          : '';
      registrarAcao(
        TipoAcao.movimentoEstoqueRegistrado,
        'Baixa de estoque: ${formatarQuantidade(mov.quantidade)}$unMov de "$nomeItemMov" '
            'no Pedido #${formatarNumeroPedido(proximoNumero)} (Mesa "${mesaAtual.numero}")',
      );
    }

    if (!context.mounted || !estaMontado()) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor:
            ThemeController.currentTheme.value.cardBackgroundColor,
        content: Text(
          'Conta da Mesa ${mesa.numero} fechada com sucesso!',
          style: ThemeController.currentTheme.value.getTextStyle(
            color: ThemeController.currentTheme.value.textColor,
          ),
        ),
      ),
    );
  }
}
