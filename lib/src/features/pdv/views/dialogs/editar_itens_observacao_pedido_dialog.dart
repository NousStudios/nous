import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';
import 'package:nous/src/features/pdv/views/widgets/programar_pedido/bloco_selecao_item_programado_widget.dart';

/// Diálogo modular para editar itens e observação de um pedido em aberto
/// (inclusive pedidos programados na fila de recebimento) sem cancelá-lo.
class EditarItensObservacaoPedidoDialog extends StatefulWidget {
  final AppTheme theme;
  final Loja loja;
  final PedidoLoja pedido;

  const EditarItensObservacaoPedidoDialog({
    super.key,
    required this.theme,
    required this.loja,
    required this.pedido,
  });

  static Future<PedidoLoja?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required Loja loja,
    required PedidoLoja pedido,
  }) {
    return showDialog<PedidoLoja>(
      context: context,
      barrierDismissible: true,
      builder: (_) => EditarItensObservacaoPedidoDialog(
        theme: theme,
        loja: loja,
        pedido: pedido,
      ),
    );
  }

  @override
  State<EditarItensObservacaoPedidoDialog> createState() =>
      _EditarItensObservacaoPedidoDialogState();
}

class _EditarItensObservacaoPedidoDialogState
    extends State<EditarItensObservacaoPedidoDialog> {
  late List<ItemVendido> _itens;
  late TextEditingController _obsController;
  final _buscaController = TextEditingController();
  String _termoBusca = '';

  // Seleção por categoria (reaproveita BlocoSelecaoItemProgramadoWidget)
  late bool _usarSelecaoPorCategoria;
  CategoriaLoja? _categoriaSelecionada;
  bool _modoItemSolto = false;
  ItemLoja? _itemSelecionado;
  VarianteItem? _varianteSelecionada;
  int _quantidadeItem = 1;
  final Map<String, int> _acompanhamentosQuantidades = {};
  final _obsItemController = TextEditingController();

  AppTheme get theme => widget.theme;

  @override
  void initState() {
    super.initState();
    _itens = List<ItemVendido>.from(widget.pedido.itens);
    _obsController = TextEditingController(text: widget.pedido.comentario);
    _usarSelecaoPorCategoria = widget.loja.categoriasLoja.isNotEmpty;
  }

  @override
  void dispose() {
    _obsController.dispose();
    _buscaController.dispose();
    _obsItemController.dispose();
    super.dispose();
  }

  double _parsePreco(String texto) {
    final limpo = texto.replaceAll(RegExp(r'[^0-9,.]'), '');
    if (limpo.isEmpty) return 0.0;
    final normalizado = limpo.contains(',')
        ? limpo.replaceAll('.', '').replaceAll(',', '.')
        : limpo;
    return double.tryParse(normalizado) ?? 0.0;
  }

  String _moeda(double v) => 'R\$ ${v.toStringAsFixed(2).replaceAll('.', ',')}';

  double get _subtotalItens =>
      _itens.fold<double>(0.0, (s, item) => s + item.subtotal);

  double get _totalCalculado {
    final bruto = _subtotalItens +
        widget.pedido.frete +
        widget.pedido.acrescimo -
        widget.pedido.desconto;
    return bruto < 0 ? 0.0 : bruto;
  }

  double get _precoBaseItemSelecionado {
    if (_itemSelecionado == null) return 0.0;
    var precoItemStr = _itemSelecionado!.preco;
    if (_varianteSelecionada != null &&
        _varianteSelecionada!.preco.trim().isNotEmpty) {
      precoItemStr = _varianteSelecionada!.preco;
    }
    var base = _parsePreco(precoItemStr);
    if (!_modoItemSolto && _categoriaSelecionada != null) {
      base += _parsePreco(_categoriaSelecionada!.preco);
    }
    return base;
  }

  double get _subtotalItemSelecionado {
    if (_itemSelecionado == null) return 0.0;
    final itensDisponiveis = widget.loja.itensLoja;
    var unitario = _precoBaseItemSelecionado;
    for (final entrada in _acompanhamentosQuantidades.entries) {
      if (entrada.value > 0) {
        final acompItem =
            itensDisponiveis.where((i) => i.id == entrada.key).firstOrNull;
        if (acompItem != null) {
          unitario += _parsePreco(acompItem.preco) * entrada.value;
        }
      }
    }
    return unitario * _quantidadeItem;
  }

  void _adicionarItemSelecionadoPorCategoria() {
    final item = _itemSelecionado;
    if (item == null) return;
    final itensDisponiveis = widget.loja.itensLoja;
    final listaAcompanhamentos = <AcompanhamentoEscolhido>[];
    for (final entrada in _acompanhamentosQuantidades.entries) {
      if (entrada.value > 0) {
        final acompItem =
            itensDisponiveis.where((i) => i.id == entrada.key).firstOrNull;
        if (acompItem != null) {
          listaAcompanhamentos.add(
            AcompanhamentoEscolhido(
              itemId: acompItem.id,
              nomeItem: acompItem.nome,
              precoItem: _parsePreco(acompItem.preco),
              quantidadePorUnidade: entrada.value,
            ),
          );
        }
      }
    }

    final precoItemNum = _parsePreco(
      (_varianteSelecionada != null &&
              _varianteSelecionada!.preco.trim().isNotEmpty)
          ? _varianteSelecionada!.preco
          : item.preco,
    );
    final precoCategoriaNum = (!_modoItemSolto && _categoriaSelecionada != null)
        ? _parsePreco(_categoriaSelecionada!.preco)
        : 0.0;
    final categoriaId = (!_modoItemSolto && _categoriaSelecionada != null)
        ? _categoriaSelecionada!.id
        : null;
    final nomeCategoria = (!_modoItemSolto && _categoriaSelecionada != null)
        ? _categoriaSelecionada!.nome
        : null;
    final varNome = _varianteSelecionada?.nome ?? '';
    final obsItem = _obsItemController.text.trim();

    setState(() {
      final idxExistente = _itens.indexWhere(
        (i) =>
            i.itemId == item.id &&
            i.categoriaId == categoriaId &&
            i.varianteNome == varNome &&
            i.acompanhamentos.isEmpty &&
            listaAcompanhamentos.isEmpty &&
            i.observacao == obsItem,
      );
      if (idxExistente >= 0) {
        final atual = _itens[idxExistente];
        _itens[idxExistente] =
            atual.copyWith(quantidade: atual.quantidade + _quantidadeItem);
      } else {
        _itens.add(
          ItemVendido(
            itemId: item.id,
            nomeItem: item.nome,
            foto: item.imagens.isNotEmpty ? item.imagens.first : '',
            categoriaId: categoriaId,
            nomeCategoria: nomeCategoria,
            varianteNome: varNome,
            precoItem: precoItemNum,
            precoCategoria: precoCategoriaNum,
            quantidade: _quantidadeItem,
            acompanhamentos: listaAcompanhamentos,
            observacao: obsItem,
          ),
        );
      }
      _itemSelecionado = null;
      _varianteSelecionada = null;
      _quantidadeItem = 1;
      _acompanhamentosQuantidades.clear();
      _obsItemController.clear();
    });
  }

  void _alterarQuantidade(int index, int delta) {
    setState(() {
      final atual = _itens[index];
      final novaQtd = atual.quantidade + delta;
      if (novaQtd <= 0) {
        _itens.removeAt(index);
      } else {
        _itens[index] = atual.copyWith(quantidade: novaQtd);
      }
    });
  }

  void _adicionarItemDoCardapio(ItemLoja item, {VarianteItem? variante}) {
    final varNome = variante?.nome ?? '';
    final precoStr = (variante != null && variante.preco.trim().isNotEmpty)
        ? variante.preco
        : item.preco;
    final precoUnit = _parsePreco(precoStr);

    setState(() {
      final idxExistente = _itens.indexWhere(
        (i) =>
            i.itemId == item.id &&
            i.varianteNome == varNome &&
            i.acompanhamentos.isEmpty,
      );
      if (idxExistente >= 0) {
        final atual = _itens[idxExistente];
        _itens[idxExistente] = atual.copyWith(quantidade: atual.quantidade + 1);
      } else {
        _itens.add(
          ItemVendido(
            itemId: item.id,
            nomeItem: item.nome,
            foto: item.imagens.isNotEmpty ? item.imagens.first : '',
            varianteNome: varNome,
            precoItem: precoUnit,
            quantidade: 1,
          ),
        );
      }
      _buscaController.clear();
      _termoBusca = '';
    });
  }

  Future<void> _aoTocarItemCardapio(ItemLoja item) async {
    if (item.variantes.isEmpty) {
      _adicionarItemDoCardapio(item);
      return;
    }
    final escolhida = await showDialog<VarianteItem>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: theme.cardBackgroundColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.borderColor),
          ),
          title: Text(
            item.nome,
            style: theme.getTextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: theme.textColor,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final v in item.variantes)
                ListTile(
                  dense: true,
                  title: Text(
                    v.nome,
                    style: theme.getTextStyle(color: theme.textColor),
                  ),
                  trailing: Text(
                    _moeda(_parsePreco(
                        v.preco.trim().isNotEmpty ? v.preco : item.preco)),
                    style: theme.getTextStyle(
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                  onTap: () => Navigator.of(ctx).pop(v),
                ),
            ],
          ),
        );
      },
    );
    if (escolhida != null && mounted) {
      _adicionarItemDoCardapio(item, variante: escolhida);
    }
  }

  void _salvar() {
    if (_itens.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: theme.cardBackgroundColor,
          content: Text(
            'O pedido precisa ter pelo menos 1 item.',
            style: theme.getTextStyle(color: theme.textColor),
          ),
        ),
      );
      return;
    }

    final obs = _obsController.text.trim();
    final novoTotal = _totalCalculado;
    final resumoItens =
        _itens.map((i) => '${i.quantidade}x ${i.nomeExibicao}').join(', ');

    final pagamentosExtrasAtualizados =
        widget.pedido.pagamentosExtras.length == 1
            ? [widget.pedido.pagamentosExtras.first.copyWith(valor: novoTotal)]
            : widget.pedido.pagamentosExtras;

    final atualizado = widget.pedido.copyWith(
      itens: _itens,
      produtoNome: resumoItens,
      valor: novoTotal,
      comentario: obs,
      pagamentosExtras: pagamentosExtrasAtualizados,
      atualizadaEm: DateTime.now().toUtc(),
    );
    Navigator.of(context).pop(atualizado);
  }

  @override
  Widget build(BuildContext context) {
    final catalogoDisponivel = widget.loja.itensLoja.where((i) {
      if (!i.ativo) return false;
      if (_termoBusca.isEmpty) return false;
      return i.nome.toLowerCase().contains(_termoBusca.toLowerCase());
    }).take(6).toList();

    return Dialog(
      backgroundColor: theme.cardBackgroundColor,
      insetPadding: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.90,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.edit_note, color: theme.textColor, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Editar Pedido #${widget.pedido.numero.toString().padLeft(4, '0')}',
                      style: theme.getTextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close,
                        color: theme.secondaryTextColor, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (widget.loja.categoriasLoja.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: _usarSelecaoPorCategoria
                              ? theme.buttonColor.withValues(alpha: 0.2)
                              : null,
                          foregroundColor: theme.textColor,
                          side: BorderSide(
                            color: _usarSelecaoPorCategoria
                                ? theme.textColor.withValues(alpha: 0.6)
                                : theme.borderColor.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () =>
                            setState(() => _usarSelecaoPorCategoria = true),
                        child: Text(
                          'Por categoria',
                          style: theme.getTextStyle(
                            fontSize: 12,
                            fontWeight: _usarSelecaoPorCategoria
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: !_usarSelecaoPorCategoria
                              ? theme.buttonColor.withValues(alpha: 0.2)
                              : null,
                          foregroundColor: theme.textColor,
                          side: BorderSide(
                            color: !_usarSelecaoPorCategoria
                                ? theme.textColor.withValues(alpha: 0.6)
                                : theme.borderColor.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () =>
                            setState(() => _usarSelecaoPorCategoria = false),
                        child: Text(
                          'Busca rápida',
                          style: theme.getTextStyle(
                            fontSize: 12,
                            fontWeight: !_usarSelecaoPorCategoria
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: theme.textColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              if (!_usarSelecaoPorCategoria) ...[
                TextField(
                  controller: _buscaController,
                  style: theme.getTextStyle(fontSize: 13, color: theme.textColor),
                  decoration: InputDecoration(
                    hintText: 'Adicionar item do cardápio...',
                    hintStyle: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                    prefixIcon: Icon(Icons.add_shopping_cart,
                        size: 18, color: theme.secondaryTextColor),
                    isDense: true,
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: theme.borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                          color: theme.borderColor.withValues(alpha: 0.6)),
                    ),
                  ),
                  onChanged: (v) => setState(() => _termoBusca = v.trim()),
                ),
                if (catalogoDisponivel.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    decoration: BoxDecoration(
                      color: theme.backgroundColor.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: theme.borderColor.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final item in catalogoDisponivel)
                          ListTile(
                            dense: true,
                            visualDensity: VisualDensity.compact,
                            title: Text(
                              item.nome,
                              style: theme.getTextStyle(
                                fontSize: 12.5,
                                color: theme.textColor,
                              ),
                            ),
                            trailing: Text(
                              item.variantes.isNotEmpty
                                  ? 'Escolher opção'
                                  : _moeda(_parsePreco(item.preco)),
                              style: theme.getTextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                            onTap: () => _aoTocarItemCardapio(item),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
              ],
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_usarSelecaoPorCategoria) ...[
                        BlocoSelecaoItemProgramadoWidget(
                          theme: theme,
                          categorias: widget.loja.categoriasLoja,
                          todosItens: widget.loja.itensLoja
                              .where((i) => i.ativo)
                              .toList(),
                          grupos: widget.loja.gruposComponentesLoja,
                          categoriaSelecionada: _categoriaSelecionada,
                          modoItemSolto: _modoItemSolto,
                          onCategoriaChanged: (cat) {
                            setState(() {
                              if (cat == null) {
                                _modoItemSolto = true;
                                _categoriaSelecionada = null;
                              } else {
                                _modoItemSolto = false;
                                _categoriaSelecionada = cat;
                              }
                              _itemSelecionado = null;
                              _varianteSelecionada = null;
                              _acompanhamentosQuantidades.clear();
                            });
                          },
                          itemSelecionado: _itemSelecionado,
                          onItemChanged: (item) {
                            setState(() {
                              _itemSelecionado = item;
                              _varianteSelecionada = null;
                              _acompanhamentosQuantidades.clear();
                            });
                          },
                          varianteSelecionada: _varianteSelecionada,
                          onVarianteChanged: (v) =>
                              setState(() => _varianteSelecionada = v),
                          acompanhamentosQuantidades:
                              _acompanhamentosQuantidades,
                          onAlterarQuantidadeAcompanhamento: (itemId, delta) {
                            setState(() {
                              final qtd =
                                  _acompanhamentosQuantidades[itemId] ?? 0;
                              final nova = qtd + delta;
                              if (nova <= 0) {
                                _acompanhamentosQuantidades.remove(itemId);
                              } else {
                                _acompanhamentosQuantidades[itemId] = nova;
                              }
                            });
                          },
                          quantidadeItem: _quantidadeItem,
                          onAlterarQuantidadeItem: (delta) {
                            setState(() {
                              final nova = _quantidadeItem + delta;
                              if (nova >= 1) _quantidadeItem = nova;
                            });
                          },
                          obsItemController: _obsItemController,
                          subtotalItemAtual: _subtotalItemSelecionado,
                          onAdicionarItem: _itemSelecionado != null
                              ? _adicionarItemSelecionadoPorCategoria
                              : null,
                          valorFormatado: _moeda,
                          precoComoNumero: _parsePreco,
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(
                        'Itens na comanda (${_itens.length})',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_itens.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Text(
                            'Nenhum item na comanda. Adicione um item acima.',
                            textAlign: TextAlign.center,
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: theme.secondaryTextColor,
                            ),
                          ),
                        ),
                      for (var i = 0; i < _itens.length; i++)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: theme.backgroundColor.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: theme.borderColor.withValues(alpha: 0.5),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _itens[i].varianteNome.isNotEmpty
                                          ? '${_itens[i].nomeExibicao} (${_itens[i].varianteNome})'
                                          : _itens[i].nomeExibicao,
                                      style: theme.getTextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: theme.textColor,
                                      ),
                                    ),
                                    Text(
                                      '${_moeda(_itens[i].precoUnitario)} cada • Sub: ${_moeda(_itens[i].subtotal)}',
                                      style: theme.getTextStyle(
                                        fontSize: 11,
                                        color: theme.secondaryTextColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  _itens[i].quantidade <= 1
                                      ? Icons.delete_outline
                                      : Icons.remove_circle_outline,
                                  size: 18,
                                  color: _itens[i].quantidade <= 1
                                      ? theme.dangerColor
                                      : theme.textColor,
                                ),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _alterarQuantidade(i, -1),
                              ),
                              Text(
                                '${_itens[i].quantidade}',
                                style: theme.getTextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: theme.textColor,
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.add_circle_outline,
                                  size: 18,
                                  color: theme.textColor,
                                ),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _alterarQuantidade(i, 1),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        'Observação do pedido',
                        style: theme.getTextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _obsController,
                        minLines: 2,
                        maxLines: 4,
                        style: theme.getTextStyle(
                            fontSize: 13, color: theme.textColor),
                        decoration: InputDecoration(
                          hintText: 'Ex.: sem cebola, entregar no portão...',
                          hintStyle: theme.getTextStyle(
                            fontSize: 12,
                            color: theme.secondaryTextColor,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: theme.borderColor),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(
                                color:
                                    theme.borderColor.withValues(alpha: 0.6)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total atualizado',
                    style: theme.getTextStyle(
                      fontSize: 13,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  Text(
                    _moeda(_totalCalculado),
                    style: theme.getTextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: theme.secondaryTextColor,
                        side: BorderSide(color: theme.borderColor),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.buttonColor,
                        foregroundColor: theme.buttonTextColor,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _salvar,
                      child: const Text('Salvar alterações'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
