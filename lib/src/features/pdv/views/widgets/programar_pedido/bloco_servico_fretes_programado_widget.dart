import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';

/// Bloco de configuração de serviço programado exclusivo para perfis Fretes e Viagens
/// (substitui a seleção de itens de cardápio/estoque no [ProgramarPedidoDialog]).
class BlocoServicoFretesProgramadoWidget extends StatelessWidget {
  final AppTheme theme;
  final String tipoServico; // 'entrega' ou 'viagem'
  final ValueChanged<String> onTipoChanged;
  final TextEditingController origemController;
  final TextEditingController destinoController;
  final TextEditingController kmController;
  final TextEditingController valorController;
  final String formaPagamento;
  final List<String> formasDisponiveis;
  final ValueChanged<String?> onFormaPagamentoChanged;
  final TextEditingController obsController;
  final VoidCallback onValorChanged;

  const BlocoServicoFretesProgramadoWidget({
    super.key,
    required this.theme,
    required this.tipoServico,
    required this.onTipoChanged,
    required this.origemController,
    required this.destinoController,
    required this.kmController,
    required this.valorController,
    required this.formaPagamento,
    required this.formasDisponiveis,
    required this.onFormaPagamentoChanged,
    required this.obsController,
    required this.onValorChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.borderColor.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Dados do Serviço Programado',
            textAlign: TextAlign.center,
            style: theme.getTextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Tipo de Serviço',
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ChoiceChip(
                label: Text(
                  'Entrega de Itens',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: tipoServico == 'entrega'
                        ? theme.buttonTextColor
                        : theme.textColor,
                  ),
                ),
                selected: tipoServico == 'entrega',
                selectedColor: theme.buttonColor,
                backgroundColor: theme.cardBackgroundColor,
                onSelected: (_) => onTipoChanged('entrega'),
              ),
              ChoiceChip(
                label: Text(
                  'Viagem de Passageiro',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    color: tipoServico == 'viagem'
                        ? theme.buttonTextColor
                        : theme.textColor,
                  ),
                ),
                selected: tipoServico == 'viagem',
                selectedColor: theme.buttonColor,
                backgroundColor: theme.cardBackgroundColor,
                onSelected: (_) => onTipoChanged('viagem'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: origemController,
            label: 'Endereço de Origem / Retirada',
          ),
          const SizedBox(height: 8),
          ThemedTextField(
            theme: theme,
            controller: destinoController,
            label: 'Endereço de Destino / Entrega',
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ThemedTextField(
                  theme: theme,
                  controller: kmController,
                  label: 'Km estimado (opcional)',
                  tipoDeTeclado:
                      const TextInputType.numberWithOptions(decimal: true),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ThemedTextField(
                  theme: theme,
                  controller: valorController,
                  label: 'Valor (R\$)',
                  tipoDeTeclado:
                      const TextInputType.numberWithOptions(decimal: true),
                  onChanged: (_) => onValorChanged(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Forma de Pagamento',
            style: theme.getTextStyle(
              fontSize: 11,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: formasDisponiveis.map((fp) {
              final sel = formaPagamento == fp;
              return ChoiceChip(
                label: Text(
                  fp,
                  style: theme.getTextStyle(
                    fontSize: 11,
                    color: sel ? theme.buttonTextColor : theme.textColor,
                  ),
                ),
                selected: sel,
                selectedColor: theme.buttonColor,
                backgroundColor: theme.cardBackgroundColor,
                onSelected: (_) => onFormaPagamentoChanged(fp),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          ThemedTextField(
            theme: theme,
            controller: obsController,
            label: 'Comentário / Observações (opcional)',
          ),
        ],
      ),
    );
  }
}
