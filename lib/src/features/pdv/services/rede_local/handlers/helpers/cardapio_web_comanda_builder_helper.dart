import 'package:nous/src/features/pdv/models/categoria_loja.dart';
import 'package:nous/src/features/pdv/models/item_loja.dart';
import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Resultado do processamento de itens do pedido web.
class ResultadoItensPedidoWeb {
  final List<ItemVendido> itens;
  final double subtotal;
  final String textoItens;

  const ResultadoItensPedidoWeb({
    required this.itens,
    required this.subtotal,
    required this.textoItens,
  });
}

/// Helper puro para montar itens e comanda formatada do Cardápio Web.
class CardapioWebComandaBuilderHelper {
  CardapioWebComandaBuilderHelper._();

  static const String _duplo = '========================================';
  static const String _simples = '----------------------------------------';

  static String linhaFmt(String esq, String dir) {
    const col = 40;
    final espaco = col - dir.length;
    if (esq.length >= espaco) {
      return '${esq.substring(0, (espaco - 1).clamp(1, esq.length))} $dir';
    }
    return '${esq.padRight(espaco)}$dir';
  }

  static String moeda(double v) => v.toStringAsFixed(2).replaceAll('.', ',');

  static String _dd(int n) => n.toString().padLeft(2, '0');

  static String formatarDataHora(DateTime dt) =>
      '${_dd(dt.day)}/${_dd(dt.month)}/${dt.year} ${_dd(dt.hour)}:${_dd(dt.minute)}';

  static ResultadoItensPedidoWeb processarItens({
    required List<dynamic> itensRaw,
    required Loja loja,
    required double Function(String) parsePreco,
  }) {
    final mapaItens = <String, ItemLoja>{
      for (final it in loja.itensLoja) it.id: it,
    };
    final categoriasAtivas =
        loja.categoriasLoja.where((c) => c.ativo && !c.excluido).toList();

    final itensPedido = <ItemVendido>[];
    double total = 0.0;
    final itensBuffer = StringBuffer();

    for (final raw in itensRaw) {
      if (raw is! Map) continue;
      final itemId = raw['itemId']?.toString() ?? '';
      final categoriaIdReq = (raw['categoriaId']?.toString() ?? '').trim();
      final qtd = (raw['quantidade'] as num?)?.toInt() ?? 0;
      final obsItem = (raw['comentario']?.toString() ?? '').trim();
      final opcoesIds = (raw['opcoesIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList();

      final itemCatalogo = mapaItens[itemId];
      if (itemCatalogo == null ||
          !itemCatalogo.ativoEfetivo ||
          itemCatalogo.oculto ||
          qtd <= 0) {
        continue;
      }

      CategoriaLoja? catSelecionada;
      if (categoriaIdReq.isNotEmpty) {
        for (final c in categoriasAtivas) {
          if (c.id == categoriaIdReq && c.itemIds.contains(itemId)) {
            catSelecionada = c;
            break;
          }
        }
      }
      catSelecionada ??= categoriasAtivas.cast<CategoriaLoja?>().firstWhere(
            (c) => c!.itemIds.contains(itemId),
            orElse: () => null,
          );

      final precoItemBase = parsePreco(itemCatalogo.preco);
      final precoCategoria =
          catSelecionada != null ? parsePreco(catSelecionada.preco) : 0.0;
      final acompanhamentos = <AcompanhamentoEscolhido>[];
      double adicional = 0.0;
      for (final opId in opcoesIds) {
        final opItem = mapaItens[opId];
        if (opItem != null && opItem.ativoEfetivo && !opItem.oculto) {
          final precoOp = parsePreco(opItem.preco);
          adicional += precoOp;
          acompanhamentos.add(
            AcompanhamentoEscolhido(
              itemId: opItem.id,
              nomeItem: opItem.nome,
              precoItem: precoOp,
              quantidadePorUnidade: 1,
            ),
          );
        }
      }

      final precoUnit = precoItemBase + precoCategoria + adicional;
      total += precoUnit * qtd;

      itensPedido.add(
        ItemVendido(
          itemId: itemCatalogo.id,
          nomeItem: itemCatalogo.nome,
          foto: itemCatalogo.imagens.isNotEmpty
              ? itemCatalogo.imagens.first
              : '',
          precoItem: precoItemBase,
          categoriaId: catSelecionada?.id,
          nomeCategoria: catSelecionada?.nome,
          precoCategoria: precoCategoria,
          quantidade: qtd,
          acompanhamentos: acompanhamentos,
          observacao: obsItem,
        ),
      );

      final subBase = (precoItemBase + precoCategoria) * qtd;
      itensBuffer.writeln(
        linhaFmt('${qtd}x ${itemCatalogo.nome}', moeda(subBase)),
      );
      for (final ac in acompanhamentos) {
        itensBuffer.writeln(
          linhaFmt(
            '   ${ac.quantidadePorUnidade}x ${ac.nomeItem} por unidade',
            moeda(ac.precoItem * ac.quantidadePorUnidade * qtd),
          ),
        );
      }
      if (obsItem.isNotEmpty) {
        itensBuffer.writeln('   Obs: $obsItem');
      }
      itensBuffer.writeln();
    }

    return ResultadoItensPedidoWeb(
      itens: itensPedido,
      subtotal: total,
      textoItens: itensBuffer.toString(),
    );
  }

  static String montarComanda({
    required Loja loja,
    required int proximoNumero,
    required DateTime agora,
    required bool ehAgendado,
    required DateTime? agendadoPara,
    required String nomeCli,
    required String cpfCli,
    required String telefoneCli,
    required String tipoEntrega,
    required String enderecoCompleto,
    required String textoItens,
    required double subtotal,
    required String origemFrete,
    required double valorFrete,
    required double totalFinal,
    required String formaPag,
    required double valorRecebido,
    required double troco,
    required String comentarioComAgendamento,
  }) {
    final dataFmt = formatarDataHora(agora);
    final agendadoFmt =
        ehAgendado && agendadoPara != null ? formatarDataHora(agendadoPara) : '';
    final rotuloFrete = origemFrete == 'isento_cliente'
        ? 'Isento (0,00)'
        : (origemFrete == 'a_combinar'
            ? 'A combinar'
            : (origemFrete == 'fora_da_area'
                ? 'Fora da area'
                : moeda(valorFrete)));

    final comandaBuffer = StringBuffer()
      ..writeln(_duplo)
      ..writeln(loja.nome.isEmpty ? 'Loja' : loja.nome)
      ..writeln('CNPJ: ${loja.cnpj}')
      ..writeln(_duplo)
      ..writeln('Pedido #${proximoNumero.toString().padLeft(4, '0')}')
      ..writeln('Data: $dataFmt');
    if (ehAgendado) {
      comandaBuffer.writeln('AGENDADO PARA: $agendadoFmt');
    }
    comandaBuffer
      ..writeln(_simples)
      ..writeln('Cliente: $nomeCli')
      ..writeln('CPF: $cpfCli')
      ..writeln('Telefone: $telefoneCli')
      ..writeln(
        tipoEntrega == 'entrega'
            ? 'Endereco: $enderecoCompleto'
            : 'Endereco: Retirada no balcao',
      )
      ..writeln(_simples)
      ..writeln('ITENS')
      ..writeln()
      ..write(textoItens)
      ..writeln(_simples)
      ..writeln(linhaFmt('Subtotal', moeda(subtotal)))
      ..writeln(linhaFmt('Frete', rotuloFrete))
      ..writeln(linhaFmt('TOTAL', moeda(totalFinal)))
      ..writeln('Pagamentos:')
      ..writeln(linhaFmt('  $formaPag', moeda(totalFinal)));
    if (troco > 0) {
      comandaBuffer
        ..writeln(linhaFmt('Troco para', moeda(valorRecebido)))
        ..writeln(linhaFmt('Troco', moeda(troco)));
    }
    if (comentarioComAgendamento.isNotEmpty) {
      comandaBuffer.writeln('Obs: $comentarioComAgendamento');
    }
    comandaBuffer
      ..writeln(_duplo)
      ..writeln('nousstudios.com.br')
      ..write(_duplo);
    return comandaBuffer.toString().trim();
  }
}
