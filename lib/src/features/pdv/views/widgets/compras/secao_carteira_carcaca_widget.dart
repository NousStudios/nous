import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/card_hover_nous.dart';
import 'package:nous/src/features/banco/services/dinheiro_centavos_helper.dart';
import 'package:nous/src/features/banco/views/banco_cartao_credito_view.dart';
import 'package:nous/src/features/banco/views/banco_conta_moeda_view.dart';
import 'package:nous/src/features/banco/views/banco_transferencia_view.dart';

/// Seção "Carteira" em "Compras e Carteira".
/// Cada item navega diretamente para sua tela específica no Banco Digital Nous.
/// A visão geral completa (`BancoDigitalView`) é aberta clicando no container "Carteira".
class SecaoCarteiraCarcacaWidget extends StatelessWidget {
  final AppTheme theme;
  final int saldoBrlCentavos;

  const SecaoCarteiraCarcacaWidget({
    super.key,
    required this.theme,
    this.saldoBrlCentavos = 0,
  });

  void _abrir(BuildContext context, Widget tela) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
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
        onTap: () => _abrir(
          context,
          BancoContaMoedaView(moeda: codigoMoeda),
        ),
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
        // 3 Cards de Moedas (R$, $, €) -> abrem a tela da moeda específica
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

        // Sub-seção Faturas Abertas -> abre a tela de Cartão de Crédito e Faturas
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
          onTap: () => _abrir(context, const BancoCartaoCreditoView()),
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
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 16,
                color: theme.secondaryTextColor,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Botão Fazer Transferência -> abre diretamente a tela de transferência
        Align(
          alignment: Alignment.centerRight,
          child: ZonaBloqueioHoverPai(
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: theme.borderColor),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => _abrir(context, const BancoTransferenciaView()),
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
          ),
        ),
      ],
    );
  }
}
