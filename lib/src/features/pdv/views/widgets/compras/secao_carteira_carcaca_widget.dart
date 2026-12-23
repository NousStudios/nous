import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/banco/views/banco_digital_view.dart';

/// Carcaça visual modular da seção "Carteira" em "Compras e Carteira".
/// Exibe o saldo real em R$ vindo do ledger imutável e abre a experiência
/// completa do Banco Digital Nous (`BancoDigitalView`, clareza estilo Nubank).
class SecaoCarteiraCarcacaWidget extends StatelessWidget {
  final AppTheme theme;
  final int saldoBrlCentavos;

  const SecaoCarteiraCarcacaWidget({
    super.key,
    required this.theme,
    this.saldoBrlCentavos = 0,
  });

  void _abrirBancoDigital(BuildContext context, {String moeda = 'BRL'}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BancoDigitalView(moedaInicial: moeda),
      ),
    );
  }

  Widget _cardMoeda(
    BuildContext context,
    String simbolo,
    String rotulo,
    String codigoMoeda, {
    String valor = '0,00',
  }) {
    return Expanded(
      child: CardHoverNous(
        theme: theme,
        destaqueInterno: true,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        onTap: () => _abrirBancoDigital(context, moeda: codigoMoeda),
        child: Column(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: theme.buttonColor,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  simbolo,
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: theme.buttonTextColor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              valor,
              style: theme.getTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: theme.textColor,
              ),
            ),
            Text(
              rotulo,
              style: theme.getTextStyle(
                fontSize: 10,
                color: theme.secondaryTextColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 3 Cards de Moedas (R$, $, €)
        Row(
          children: [
            _cardMoeda(
              context,
              'R\$',
              'Real',
              'BRL',
              valor: DinheiroCentavosHelper.formatarBrl(
                saldoBrlCentavos,
                incluirSimbolo: false,
              ),
            ),
            const SizedBox(width: 10),
            _cardMoeda(context, '\$', 'Dólar', 'USD'),
            const SizedBox(width: 10),
            _cardMoeda(context, '€', 'Euro', 'EUR'),
          ],
        ),
        const SizedBox(height: 14),

        // Sub-seção Faturas Abertas
        Center(
          child: Text(
            'Faturas Abertas',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.secondaryTextColor,
            ),
          ),
        ),
        const SizedBox(height: 8),
        CardHoverNous(
          theme: theme,
          destaqueInterno: true,
          borderRadius: 10,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          onTap: () => _abrirBancoDigital(context),
          child: Row(
            children: [
              Icon(
                Icons.credit_card_outlined,
                size: 18,
                color: theme.textColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Nenhuma fatura em aberto',
                  style: theme.getTextStyle(
                    fontSize: 12.5,
                    color: theme.textColor,
                  ),
                ),
              ),
              Text(
                'R\$ 0,00',
                style: theme.getTextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: theme.secondaryTextColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Botões de ação (Abrir Banco Nous + Fazer Transferência)
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            TextButton.icon(
              onPressed: () => _abrirBancoDigital(context),
              icon: Icon(
                Icons.account_balance_outlined,
                size: 16,
                color: theme.textColor,
              ),
              label: Text(
                'Ver prévia do Banco',
                style: theme.getTextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: theme.textColor,
                ),
              ),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: theme.borderColor),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => _abrirBancoDigital(context),
              icon: Icon(
                Icons.swap_horiz_rounded,
                size: 16,
                color: theme.textColor,
              ),
              label: Text(
                'Fazer Transferência',
                style: theme.getTextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
