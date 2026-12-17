import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';
import 'package:nous/src/features/pdv/models/configuracoes_impressora.dart';

const Map<String, String> _rotulosCamposComanda = {
  'cnpj': 'CNPJ',
  'telefone': 'Telefone',
  'endereco': 'Endereço',
  'email': 'Email',
  'redesSociais': 'Redes sociais',
  'descricao': 'Descrição',
  'divida': 'Saldo devedor',
};

/// Container de checkboxes para ajustar em tempo real quais dados do cliente
/// aparecem na comanda antes de finalizar o pedido.
class CamposClienteComandaCheckboxWidget extends StatelessWidget {
  final AppTheme theme;
  final Cliente? cliente;
  final List<String> camposSelecionados;
  final ValueChanged<String> onAlternarCampo;

  const CamposClienteComandaCheckboxWidget({
    super.key,
    required this.theme,
    required this.cliente,
    required this.camposSelecionados,
    required this.onAlternarCampo,
  });

  @override
  Widget build(BuildContext context) {
    if (cliente == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.backgroundColor.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: theme.borderColor.withValues(alpha: 0.6),
          ),
        ),
        child: Text(
          'Selecione um cliente cadastrado para escolher quais dados aparecem na comanda.',
          textAlign: TextAlign.center,
          style: theme.getTextStyle(
            fontSize: 11.5,
            color: theme.secondaryTextColor,
          ),
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: theme.backgroundColor.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: theme.borderColor.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'Dados do cliente na comanda',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 0,
            alignment: WrapAlignment.center,
            children: [
              for (final chave in kCamposClienteComanda)
                _buildCheckbox(chave),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCheckbox(String chave) {
    final marcado = camposSelecionados.contains(chave);
    final rotulo = _rotulosCamposComanda[chave] ?? chave;
    return InkWell(
      onTap: () => onAlternarCampo(chave),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 26,
              height: 26,
              child: Checkbox(
                value: marcado,
                activeColor: theme.buttonColor,
                checkColor: theme.buttonTextColor,
                side: BorderSide(color: theme.borderColor),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: (_) => onAlternarCampo(chave),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              rotulo,
              style: theme.getTextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
