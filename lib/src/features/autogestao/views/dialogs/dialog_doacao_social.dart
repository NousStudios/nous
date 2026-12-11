import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

class ResultadoDoacaoSocial {
  final double valor;
  final String descricao;

  const ResultadoDoacaoSocial({
    required this.valor,
    required this.descricao,
  });
}

/// Diálogo transparente para registrar doação pública em uma Pasta ou Projeto.
class DialogDoacaoSocial extends StatefulWidget {
  final AppTheme theme;
  final String tituloAlvo;

  const DialogDoacaoSocial({
    super.key,
    required this.theme,
    required this.tituloAlvo,
  });

  static Future<ResultadoDoacaoSocial?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String tituloAlvo,
  }) {
    return showDialog<ResultadoDoacaoSocial>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: theme.cardBackgroundColor,
        insetPadding: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: theme.borderColor),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 440,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: SingleChildScrollView(
            child: DialogDoacaoSocial(
              theme: theme,
              tituloAlvo: tituloAlvo,
            ),
          ),
        ),
      ),
    );
  }

  @override
  State<DialogDoacaoSocial> createState() => _DialogDoacaoSocialState();
}

class _DialogDoacaoSocialState extends State<DialogDoacaoSocial> {
  final TextEditingController _valorCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  String? _erro;

  @override
  void dispose() {
    _valorCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _confirmar() {
    final limpo = _valorCtrl.text.trim().replaceAll(',', '.');
    final valor = double.tryParse(limpo) ?? 0.0;
    if (valor <= 0) {
      setState(() => _erro = 'Informe um valor maior que zero.');
      return;
    }
    Navigator.of(context).pop(
      ResultadoDoacaoSocial(
        valor: valor,
        descricao: _descCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.volunteer_activism_outlined, color: theme.textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Contribuir para ${widget.tituloAlvo}',
                  style: theme.getTextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: theme.textColor,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close, color: theme.secondaryTextColor),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'A contribuição entra imediatamente no livro-caixa público transparente e fica visível para todos os cidadãos.',
            style: theme.getTextStyle(
              fontSize: 12.5,
              color: theme.secondaryTextColor,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Valor da Contribuição (R\$) *',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _valorCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: theme.getTextStyle(fontSize: 15, color: theme.textColor),
            decoration: InputDecoration(
              prefixText: 'R\$ ',
              prefixStyle: theme.getTextStyle(
                fontSize: 15,
                color: theme.secondaryTextColor,
              ),
              hintText: '0,00',
              hintStyle: theme.getTextStyle(color: theme.secondaryTextColor),
              errorText: _erro,
              filled: true,
              fillColor: theme.backgroundColor.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.borderColor),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Mensagem ou Destino (opcional)',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            style: theme.getTextStyle(fontSize: 13.5, color: theme.textColor),
            decoration: InputDecoration(
              hintText: 'Ex.: Apoio para materiais da obra comunitária',
              hintStyle: theme.getTextStyle(
                fontSize: 12.5,
                color: theme.secondaryTextColor,
              ),
              filled: true,
              fillColor: theme.backgroundColor.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: theme.borderColor),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(
                  'Cancelar',
                  style: theme.getTextStyle(color: theme.secondaryTextColor),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                onPressed: _confirmar,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.textColor,
                  foregroundColor: theme.backgroundColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'Registrar Contribuição',
                  style: theme.getTextStyle(
                    fontWeight: FontWeight.bold,
                    color: theme.backgroundColor,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
