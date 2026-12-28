import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/custom_app_bar.dart';
import 'package:nous/src/features/pdv/data/gestao_financeira_nous_dados.dart';
import 'package:nous/src/features/pdv/views/widgets/gestao_nous/card_pasta_nous_gestao_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/gestao_nous/carrossel_etapas_nous_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/gestao_nous/carrossel_hardware_nous_widget.dart';
import 'package:nous/src/features/pdv/views/widgets/gestao_nous/secao_apoio_nous_widget.dart';

/// Tela de Gestão Financeira Coletiva e Transparência Radical do SuperApp Nous.
/// Espelha fielmente os dados e o formato editorial de `www.nousstudios.com.br/apoio.html`
/// e mantém o livro-caixa sincronizado da Pasta Pública "Nous".
class GestaoFinanceiraNousView extends StatelessWidget {
  final AppTheme theme;

  const GestaoFinanceiraNousView({
    super.key,
    required this.theme,
  });

  static const String chavePixOficial =
      GestaoFinanceiraNousDados.chavePixOficial;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: const CustomAppBar(
        title: 'Gestão Financeira do Nous',
      ),
      body: SafeArea(
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
                children: [
                  _buildHeroEditorial(),
                  _buildDivisorSecao(),
                  CardPastaNousGestaoWidget(theme: theme),
                  _buildDivisorSecao(),
                  CarrosselEtapasNousWidget(theme: theme),
                  _buildDivisorSecao(),
                  SecaoApoioNousWidget(theme: theme),
                  _buildDivisorSecao(),
                  CarrosselHardwareNousWidget(theme: theme),
                  const SizedBox(height: 36),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroEditorial() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            GestaoFinanceiraNousDados.kickerHero.toUpperCase(),
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: theme.secondaryTextColor,
            ).copyWith(letterSpacing: 1.5),
          ),
          const SizedBox(height: 10),
          Text(
            GestaoFinanceiraNousDados.tituloHero,
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 34,
              fontWeight: FontWeight.normal,
              color: theme.textColor,
            ).copyWith(height: 1.05),
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Text(
              GestaoFinanceiraNousDados.leadHero,
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 14.5,
                color: theme.secondaryTextColor,
              ).copyWith(height: 1.55),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivisorSecao() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28),
      child: Divider(
        height: 1,
        thickness: 1,
        color: theme.borderColor.withValues(alpha: 0.45),
      ),
    );
  }
}
