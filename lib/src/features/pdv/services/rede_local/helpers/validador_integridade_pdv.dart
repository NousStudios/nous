import 'package:nous/src/features/pdv/models/loja.dart';
import 'package:nous/src/features/pdv/models/movimento_estoque.dart';
import 'package:nous/src/features/pdv/models/pedido_loja.dart';

/// Resultado da validação de integridade de um payload recebido pelo balcão.
class ResultadoValidacaoIntegridade {
  final bool valido;
  final String motivo;

  const ResultadoValidacaoIntegridade._(this.valido, this.motivo);

  static const ok = ResultadoValidacaoIntegridade._(true, '');

  factory ResultadoValidacaoIntegridade.erro(String motivo) =>
      ResultadoValidacaoIntegridade._(false, motivo);
}

/// Valida valores numéricos, limites de desconto e consistência de catálogo
/// em pedidos e movimentos de estoque recebidos pela rede local.
class ValidadorIntegridadePdv {
  ValidadorIntegridadePdv._();

  static bool _numeroInvalido(double valor, {bool permitirZero = true}) {
    if (valor.isNaN || valor.isInfinite) return true;
    return permitirZero ? valor < 0 : valor <= 0;
  }

  /// Valida a integridade numérica de [pedido] e, quando [ehAutoatendimento]
  /// for verdadeiro, garante que os preços dos itens existentes no catálogo
  /// da [loja] não tenham sido reduzidos abaixo do preço cadastrado.
  static ResultadoValidacaoIntegridade validarPedido(
    PedidoLoja pedido,
    Loja loja, {
    bool ehAutoatendimento = false,
  }) {
    if (pedido.id.trim().isEmpty) {
      return ResultadoValidacaoIntegridade.erro('Pedido sem identificador.');
    }

    if (_numeroInvalido(pedido.valor) ||
        _numeroInvalido(pedido.desconto) ||
        _numeroInvalido(pedido.acrescimo) ||
        _numeroInvalido(pedido.frete) ||
        _numeroInvalido(pedido.valorPago) ||
        _numeroInvalido(pedido.troco)) {
      return ResultadoValidacaoIntegridade.erro(
        'Valores financeiros inválidos ou negativos no pedido.',
      );
    }

    double subtotalItens = 0.0;
    for (final item in pedido.itens) {
      if (_numeroInvalido(item.quantidade.toDouble(), permitirZero: false) ||
          _numeroInvalido(item.precoItem) ||
          _numeroInvalido(item.precoCategoria)) {
        return ResultadoValidacaoIntegridade.erro(
          'Item "${item.nomeItem}" possui quantidade ou preço inválido.',
        );
      }

      for (final acomp in item.acompanhamentos) {
        if (_numeroInvalido(acomp.precoItem) ||
            acomp.quantidadePorUnidade <= 0) {
          return ResultadoValidacaoIntegridade.erro(
            'Acompanhamento "${acomp.nomeItem}" possui valor ou quantidade inválida.',
          );
        }
      }

      if (ehAutoatendimento && pedido.desconto > 0.01) {
        return ResultadoValidacaoIntegridade.erro(
          'Desconto manual não permitido em pedidos de autoatendimento.',
        );
      }

      if (ehAutoatendimento && item.itemId.isNotEmpty) {
        final itemCatalogo = loja.itensLoja
            .where((i) => i.ativo && i.id == item.itemId)
            .firstOrNull;
        final precoCatalogo = itemCatalogo == null
            ? null
            : double.tryParse(
                itemCatalogo.preco.replaceAll(',', '.').trim(),
              );
        if (precoCatalogo != null &&
            precoCatalogo > 0 &&
            item.precoItem + 0.01 < precoCatalogo) {
          return ResultadoValidacaoIntegridade.erro(
            'Preço do item "${item.nomeItem}" diverge do catálogo da loja.',
          );
        }
        if (item.categoriaId != null && item.categoriaId!.isNotEmpty) {
          final catCatalogo = loja.categoriasLoja
              .where((c) => c.ativo && c.id == item.categoriaId)
              .firstOrNull;
          final precoCat = catCatalogo == null
              ? null
              : double.tryParse(
                  catCatalogo.preco.replaceAll(',', '.').trim(),
                );
          if (precoCat != null &&
              precoCat > 0 &&
              item.precoCategoria + 0.01 < precoCat) {
            return ResultadoValidacaoIntegridade.erro(
              'Preço da categoria do item "${item.nomeItem}" diverge do catálogo.',
            );
          }
        }
      }

      subtotalItens += item.subtotal;
    }

    if (ehAutoatendimento && pedido.itens.isNotEmpty) {
      final totalEsperado =
          subtotalItens + pedido.frete + pedido.acrescimo - pedido.desconto;
      if ((pedido.valor - totalEsperado).abs() > 0.05) {
        return ResultadoValidacaoIntegridade.erro(
          'Total do pedido diverge da soma dos itens.',
        );
      }
    }

    if (pedido.itens.isNotEmpty &&
        pedido.desconto > subtotalItens + pedido.acrescimo + pedido.frete + 0.01) {
      return ResultadoValidacaoIntegridade.erro(
        'Desconto excede o valor bruto do pedido.',
      );
    }

    for (final pag in pedido.pagamentosExtras) {
      if (_numeroInvalido(pag.valor)) {
        return ResultadoValidacaoIntegridade.erro(
          'Pagamento extra com valor inválido.',
        );
      }
    }

    for (final abate in pedido.pagamentosFiado) {
      if (_numeroInvalido(abate.valor, permitirZero: false)) {
        return ResultadoValidacaoIntegridade.erro(
          'Abatimento fiado com valor inválido.',
        );
      }
    }

    return ResultadoValidacaoIntegridade.ok;
  }

  /// Valida um [MovimentoEstoque] antes de persisti-lo no servidor balcão.
  static ResultadoValidacaoIntegridade validarMovimentoEstoque(
    MovimentoEstoque movimento,
  ) {
    if (movimento.id.trim().isEmpty || movimento.itemId.trim().isEmpty) {
      return ResultadoValidacaoIntegridade.erro(
        'Movimento de estoque sem ID ou item associado.',
      );
    }
    if (_numeroInvalido(movimento.quantidade, permitirZero: false)) {
      return ResultadoValidacaoIntegridade.erro(
        'Quantidade do movimento de estoque deve ser positiva.',
      );
    }
    if (_numeroInvalido(movimento.custoUnitario)) {
      return ResultadoValidacaoIntegridade.erro(
        'Custo unitário do movimento de estoque não pode ser negativo.',
      );
    }
    return ResultadoValidacaoIntegridade.ok;
  }
}
