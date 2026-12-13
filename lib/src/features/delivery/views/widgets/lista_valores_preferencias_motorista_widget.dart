import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/delivery/models/configuracao_motorista.dart';
import 'package:nous/src/features/delivery/views/dialogs/dialogs_config_motorista.dart';

/// Faixa horizontal de cartões para configurar R$/Km, taxas de condomínios e bairros.
class ListaValoresPreferenciasMotoristaWidget extends StatelessWidget {
  final AppTheme theme;
  final ConfiguracaoMotorista config;
  final ScrollController scrollController;
  final Future<void> Function(ConfiguracaoMotorista nova) onAtualizarConfig;

  const ListaValoresPreferenciasMotoristaWidget({
    super.key,
    required this.theme,
    required this.config,
    required this.scrollController,
    required this.onAtualizarConfig,
  });

  @override
  Widget build(BuildContext context) {
    final valorKmTexto = config.valorPorKm > 0
        ? 'R\$ ${config.valorPorKm.toStringAsFixed(2).replaceAll('.', ',')}'
        : 'Definir valor';
    final condTexto = config.taxasCondominios.isEmpty
        ? 'Nome dos condomínios...'
        : '${config.taxasCondominios.length} cadastrado(s)';
    final bairrosTexto = config.bairrosPreferenciais.isEmpty
        ? 'Definir bairros...'
        : config.bairrosPreferenciais.join(', ');

    final cards = [
      (
        titulo: 'R\$ por Km',
        valor: valorKmTexto,
        onTap: () async {
          final nova = await DialogsConfigMotorista.editarValorKm(
            context,
            theme: theme,
            atual: config,
          );
          if (nova != null) await onAtualizarConfig(nova);
        },
      ),
      (
        titulo: 'Taxa para Condomínios',
        valor: condTexto,
        onTap: () async {
          final nova = await DialogsConfigMotorista.editarTaxasCondominios(
            context,
            theme: theme,
            atual: config,
          );
          if (nova != null) await onAtualizarConfig(nova);
        },
      ),
      (
        titulo: 'Bairros Preferenciais',
        valor: bairrosTexto,
        onTap: () async {
          final nova = await DialogsConfigMotorista.editarBairrosPreferenciais(
            context,
            theme: theme,
            atual: config,
          );
          if (nova != null) await onAtualizarConfig(nova);
        },
      ),
    ];

    return SizedBox(
      height: 76,
      child: ListView.separated(
        controller: scrollController,
        scrollDirection: Axis.horizontal,
        itemCount: cards.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final c = cards[index];
          return InkWell(
            onTap: c.onTap,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 175,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    c.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 11,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    c.valor,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.getTextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
