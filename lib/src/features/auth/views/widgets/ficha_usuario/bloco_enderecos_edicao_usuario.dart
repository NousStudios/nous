import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/utils/texto_formatters.dart';
import 'package:nous/src/features/pdv/models/cliente.dart';

/// Conjunto de controllers para edição de um endereço adicional na Identidade do Usuário.
class EnderecoUsuarioFormItem {
  final String id;
  final TextEditingController rotulo;
  final TextEditingController cep;
  final TextEditingController endereco;
  final TextEditingController numero;
  final TextEditingController complemento;
  String ultimoCepConsultado;

  EnderecoUsuarioFormItem({
    required this.id,
    String rotulo = '',
    String cep = '',
    String endereco = '',
    String numero = '',
    String complemento = '',
  })  : rotulo = TextEditingController(text: rotulo),
        cep = TextEditingController(text: cep),
        endereco = TextEditingController(text: endereco),
        numero = TextEditingController(text: numero),
        complemento = TextEditingController(text: complemento),
        ultimoCepConsultado = cep.replaceAll(RegExp(r'\D'), '');

  factory EnderecoUsuarioFormItem.fromEndereco(EnderecoCliente e) {
    return EnderecoUsuarioFormItem(
      id: e.id.isNotEmpty
          ? e.id
          : 'end_${DateTime.now().microsecondsSinceEpoch}',
      rotulo: e.rotulo,
      cep: e.cep,
      endereco: e.endereco,
      numero: e.numero,
      complemento: e.complemento,
    );
  }

  EnderecoCliente toEndereco() {
    return EnderecoCliente(
      id: id,
      rotulo: rotulo.text.trim(),
      cep: cep.text.trim(),
      endereco: endereco.text.trim(),
      numero: numero.text.trim(),
      complemento: complemento.text.trim(),
      principal: false,
    );
  }

  void dispose() {
    rotulo.dispose();
    cep.dispose();
    endereco.dispose();
    numero.dispose();
    complemento.dispose();
  }
}

/// Lista editável de endereços adicionais na janela Identidade do Usuário.
class BlocoEnderecosEdicaoUsuario extends StatelessWidget {
  final AppTheme theme;
  final List<EnderecoUsuarioFormItem> itens;
  final VoidCallback onAdicionar;
  final ValueChanged<int> onRemover;
  final void Function(int index, String cep) onAlterarCep;

  const BlocoEnderecosEdicaoUsuario({
    super.key,
    required this.theme,
    required this.itens,
    required this.onAdicionar,
    required this.onRemover,
    required this.onAlterarCep,
  });

  Widget _campo(
    String rotulo,
    TextEditingController controller, {
    String? dica,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
    bool capitalizar = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        onChanged: onChanged,
        inputFormatters:
            capitalizar ? [PrimeiraLetraMaiusculaFormatter()] : null,
        style: theme.getTextStyle(fontSize: 12.5, color: theme.textColor),
        cursorColor: theme.textColor,
        decoration: InputDecoration(
          labelText: rotulo,
          labelStyle: theme.getTextStyle(
            fontSize: 11,
            color: theme.secondaryTextColor,
          ),
          hintText: dica,
          hintStyle: theme.getTextStyle(
            fontSize: 11,
            color: theme.secondaryTextColor,
          ),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: theme.borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: theme.borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: BorderSide(color: theme.textColor),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < itens.length; i++) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor.withValues(alpha: 0.6),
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
                              ? itens[i].rotulo.text.trim()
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
                  _campo(
                    'Rótulo (Casa, Trabalho...)',
                    itens[i].rotulo,
                    capitalizar: true,
                  ),
                  _campo(
                    'CEP',
                    itens[i].cep,
                    dica: '00000-000',
                    keyboardType: TextInputType.number,
                    onChanged: (v) => onAlterarCep(i, v),
                  ),
                  _campo(
                    'Endereço',
                    itens[i].endereco,
                    dica: 'Rua, bairro, cidade - UF',
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _campo(
                          'Número',
                          itens[i].numero,
                          dica: 'Ex: 120',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _campo(
                          'Complemento',
                          itens[i].complemento,
                          dica: 'Apto, bloco...',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.textColor,
                side: BorderSide(
                  color: theme.borderColor.withValues(alpha: 0.7),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onAdicionar,
              icon: const Icon(Icons.add_location_alt_outlined, size: 15),
              label: Text(
                'Adicionar endereço',
                style: theme.getTextStyle(
                  fontSize: 11.5,
                  color: theme.textColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
