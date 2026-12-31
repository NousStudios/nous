import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/texto_formatters.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';

/// Conjunto de controladores para um endereço adicional em edição no formulário de cliente.
class EnderecoAdicionalFormItem {
  final String id;
  final TextEditingController rotulo;
  final TextEditingController endereco;
  final TextEditingController numero;
  final TextEditingController complemento;
  final TextEditingController cep;
  final TextEditingController freteFixo;

  EnderecoAdicionalFormItem({
    required this.id,
    String rotulo = '',
    String endereco = '',
    String numero = '',
    String complemento = '',
    String cep = '',
    String freteFixo = '',
  })  : rotulo = TextEditingController(text: rotulo),
        endereco = TextEditingController(text: endereco),
        numero = TextEditingController(text: numero),
        complemento = TextEditingController(text: complemento),
        cep = TextEditingController(text: cep),
        freteFixo = TextEditingController(text: freteFixo);

  void dispose() {
    rotulo.dispose();
    endereco.dispose();
    numero.dispose();
    complemento.dispose();
    cep.dispose();
    freteFixo.dispose();
  }
}

/// Seção modular de múltiplos endereços adicionais dentro de [FormularioClienteWidget].
class ListaEnderecosAdicionaisWidget extends StatelessWidget {
  final AppTheme theme;
  final List<EnderecoAdicionalFormItem> itens;
  final VoidCallback onAdicionar;
  final ValueChanged<int> onRemover;

  const ListaEnderecosAdicionaisWidget({
    super.key,
    required this.theme,
    required this.itens,
    required this.onAdicionar,
    required this.onRemover,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < itens.length; i++) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: theme.backgroundColor.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: theme.borderColor.withValues(alpha: 0.55),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: theme.secondaryTextColor,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        itens[i].rotulo.text.trim().isNotEmpty
                            ? 'Endereço: ${itens[i].rotulo.text.trim()}'
                            : 'Endereço adicional ${i + 1}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.getTextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 28,
                        minHeight: 28,
                      ),
                      tooltip: 'Remover endereço',
                      icon: Icon(
                        Icons.delete_outline,
                        size: 17,
                        color: theme.dangerColor,
                      ),
                      onPressed: () => onRemover(i),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: ThemedTextField(
                        theme: theme,
                        controller: itens[i].rotulo,
                        label: 'Rótulo (Casa, Trabalho...)',
                        formatadores: [PrimeiraLetraMaiusculaFormatter()],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 1,
                      child: ThemedTextField(
                        theme: theme,
                        controller: itens[i].freteFixo,
                        label: 'Frete R\$',
                        tipoDeTeclado: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        formatadores: [
                          FilteringTextInputFormatter.allow(RegExp(r'[0-9,]')),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: ThemedTextField(
                        theme: theme,
                        controller: itens[i].endereco,
                        label: 'Endereço',
                        formatadores: [PrimeiraLetraMaiusculaFormatter()],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 1,
                      child: ThemedTextField(
                        theme: theme,
                        controller: itens[i].numero,
                        label: 'Nº',
                        tipoDeTeclado: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 2,
                      child: ThemedTextField(
                        theme: theme,
                        controller: itens[i].complemento,
                        label: 'Complemento',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 1,
                      child: ThemedTextField(
                        theme: theme,
                        controller: itens[i].cep,
                        label: 'CEP',
                        tipoDeTeclado: TextInputType.number,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Frete vazio herda o padrão do cliente ou da loja; 0 isenta este endereço.',
                  style: theme.getTextStyle(
                    fontSize: 10,
                    color: theme.secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: theme.textColor,
              side: BorderSide(
                color: theme.borderColor.withValues(alpha: 0.8),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onAdicionar,
            icon: const Icon(Icons.add_location_alt_outlined, size: 16),
            label: Text(
              'Adicionar endereço',
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.textColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
