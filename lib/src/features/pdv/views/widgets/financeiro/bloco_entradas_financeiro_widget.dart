import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Bloco que exibe o resumo de entradas agrupadas por forma de pagamento.
class BlocoEntradasFinanceiroWidget extends StatelessWidget {
  final AppTheme theme;
  final List<String> formasDePagamento;
  final double Function(String forma) entradasPorForma;
  final double totalEntradas;
  final String Function(double valor) valorFormatado;
  final BoxDecoration Function(AppTheme theme) decoracaoBloco;
  final Widget Function(AppTheme theme, String texto) tituloDoBloco;
  final Widget Function(
    AppTheme theme,
    String rotulo,
    String valor, {
    bool destaque,
    bool negativo,
  }) linha;

  const BlocoEntradasFinanceiroWidget({
    super.key,
    required this.theme,
    required this.formasDePagamento,
    required this.entradasPorForma,
    required this.totalEntradas,
    required this.valorFormatado,
    required this.decoracaoBloco,
    required this.tituloDoBloco,
    required this.linha,
  });

  static bool _ehPrazo(String forma) {
    final lower = forma.trim().toLowerCase();
    return lower == 'à prazo' || lower == 'a prazo';
  }

  @override
  Widget build(BuildContext context) {
    final formasReais = formasDePagamento.where((f) => !_ehPrazo(f)).toList();
    final formasPrazo = formasDePagamento.where(_ehPrazo).toList();
    final totalAPrazoPeriodo = formasPrazo.fold<double>(
      0.0,
      (soma, f) => soma + entradasPorForma(f),
    );

    return Container(
      width: 320,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: decoracaoBloco(theme),
      child: Column(
        children: [
          tituloDoBloco(theme, 'Entradas por forma de pagamento'),
          for (final forma in formasReais)
            linha(theme, forma, valorFormatado(entradasPorForma(forma))),
          const Divider(height: 20),
          linha(
            theme,
            'Total de entradas',
            valorFormatado(totalEntradas),
            destaque: true,
          ),
          if (totalAPrazoPeriodo > 0.005) ...[
            const SizedBox(height: 6),
            linha(
              theme,
              'Vendas À Prazo (informativo)',
              valorFormatado(totalAPrazoPeriodo),
            ),
          ],
        ],
      ),
    );
  }
}
