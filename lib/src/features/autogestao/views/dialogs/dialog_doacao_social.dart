import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/autogestao/models/movimento_orcamento_social.dart';

class ResultadoMovimentoSocial {
  final TipoMovimentoOrcamentoSocial tipo;
  final double valor;
  final String motivo;
  final String comentario;

  const ResultadoMovimentoSocial({
    required this.tipo,
    required this.valor,
    required this.motivo,
    required this.comentario,
  });
}

/// Diálogo transparente para registrar Entrada (Depositar) ou Saída (criador)
/// com Valor, Motivo e Comentário do usuário.
class DialogDoacaoSocial extends StatefulWidget {
  final AppTheme theme;
  final String tituloAlvo;
  final bool permitirSaida;
  final double saldoDisponivel;

  const DialogDoacaoSocial({
    super.key,
    required this.theme,
    required this.tituloAlvo,
    this.permitirSaida = false,
    this.saldoDisponivel = 0.0,
  });

  static Future<ResultadoMovimentoSocial?> mostrar(
    BuildContext context, {
    required AppTheme theme,
    required String tituloAlvo,
    bool permitirSaida = false,
    double saldoDisponivel = 0.0,
  }) {
    return showDialog<ResultadoMovimentoSocial>(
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
            maxWidth: 460,
            maxHeight: MediaQuery.sizeOf(dialogCtx).height * 0.90,
          ),
          child: SingleChildScrollView(
            child: DialogDoacaoSocial(
              theme: theme,
              tituloAlvo: tituloAlvo,
              permitirSaida: permitirSaida,
              saldoDisponivel: saldoDisponivel,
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
  final TextEditingController _motivoCtrl = TextEditingController();
  final TextEditingController _comentarioCtrl = TextEditingController();
  bool _ehSaida = false;
  String? _erro;

  @override
  void dispose() {
    _valorCtrl.dispose();
    _motivoCtrl.dispose();
    _comentarioCtrl.dispose();
    super.dispose();
  }

  void _confirmar() {
    final limpo = _valorCtrl.text.trim().replaceAll(',', '.');
    final valor = double.tryParse(limpo) ?? 0.0;
    final motivo = _motivoCtrl.text.trim();
    if (valor <= 0) {
      setState(() => _erro = 'Informe um valor maior que zero.');
      return;
    }
    if (_ehSaida && valor > widget.saldoDisponivel) {
      setState(() => _erro = 'Saldo insuficiente para registrar esta saída.');
      return;
    }
    if (motivo.isEmpty) {
      setState(() => _erro = 'Informe o motivo da movimentação.');
      return;
    }
    Navigator.of(context).pop(
      ResultadoMovimentoSocial(
        tipo: _ehSaida
            ? TipoMovimentoOrcamentoSocial.repasseProjeto
            : TipoMovimentoOrcamentoSocial.doacao,
        valor: valor,
        motivo: motivo,
        comentario: _comentarioCtrl.text.trim(),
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
              Icon(Icons.account_balance_wallet_outlined, color: theme.textColor),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Movimentar ${widget.tituloAlvo}',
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
          if (widget.permitirSaida) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _ehSaida = false),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: !_ehSaida
                          ? theme.textColor
                          : Colors.transparent,
                      side: BorderSide(color: theme.borderColor),
                    ),
                    child: Text(
                      'Depositar (Entrada)',
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: !_ehSaida
                            ? theme.backgroundColor
                            : theme.textColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _ehSaida = true),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: _ehSaida
                          ? theme.dangerColor
                          : Colors.transparent,
                      side: BorderSide(
                        color: _ehSaida ? theme.dangerColor : theme.borderColor,
                      ),
                    ),
                    child: Text(
                      'Registrar Saída',
                      style: theme.getTextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _ehSaida
                            ? theme.backgroundColor
                            : theme.dangerColor,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Valor (R\$) *',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 5),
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
            _ehSaida ? 'Motivo da Saída *' : 'Motivo da Entrada *',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: _motivoCtrl,
            style: theme.getTextStyle(fontSize: 13.5, color: theme.textColor),
            decoration: InputDecoration(
              hintText: _ehSaida
                  ? 'Ex.: Pagamento de material / servidor / repasse'
                  : 'Ex.: Contribuição espontânea / apoio mensal',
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
          const SizedBox(height: 12),
          Text(
            'Comentário (opcional)',
            style: theme.getTextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.textColor,
            ),
          ),
          const SizedBox(height: 5),
          TextField(
            controller: _comentarioCtrl,
            maxLines: 2,
            style: theme.getTextStyle(fontSize: 13.5, color: theme.textColor),
            decoration: InputDecoration(
              hintText: 'Detalhes transparentes visíveis no histórico...',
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
          if (_erro != null) ...[
            const SizedBox(height: 10),
            Text(
              _erro!,
              style: theme.getTextStyle(
                fontSize: 12,
                color: theme.dangerColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 16),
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
                  backgroundColor:
                      _ehSaida ? theme.dangerColor : theme.buttonColor,
                  foregroundColor: _ehSaida
                      ? theme.backgroundColor
                      : theme.buttonTextColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  _ehSaida ? 'Confirmar Saída' : 'Confirmar Depósito',
                  style: theme.getTextStyle(
                    fontWeight: FontWeight.bold,
                    color: _ehSaida
                        ? theme.backgroundColor
                        : theme.buttonTextColor,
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
