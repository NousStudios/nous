import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';

/// Cartão visual estilizado (físico ou virtual) seguindo integralmente o tema Nous.
class BancoCartaoVisualWidget extends StatelessWidget {
  final AppTheme theme;
  final String titular;
  final String finalCartao;
  final String validade;
  final bool virtual;
  final bool bloqueado;

  const BancoCartaoVisualWidget({
    super.key,
    required this.theme,
    required this.titular,
    required this.finalCartao,
    this.validade = '12/31',
    this.virtual = false,
    this.bloqueado = false,
  });

  @override
  Widget build(BuildContext context) {
    final fundo = bloqueado
        ? theme.backgroundColor.withValues(alpha: 0.7)
        : theme.buttonColor;
    final corTexto = bloqueado ? theme.secondaryTextColor : theme.buttonTextColor;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: bloqueado
              ? theme.borderColor
              : theme.buttonTextColor.withValues(alpha: 0.2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.account_balance_rounded,
                    size: 20,
                    color: corTexto,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'NOUS',
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: corTexto,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: corTexto.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  bloqueado
                      ? 'Bloqueado'
                      : (virtual ? 'Virtual' : 'Físico'),
                  style: theme.getTextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: corTexto,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Row(
            children: [
              Icon(Icons.nfc_rounded, size: 22, color: corTexto),
              const SizedBox(width: 12),
              Text(
                '••••  ••••  ••••  $finalCartao',
                style: theme.getTextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: corTexto,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  titular.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: corTexto.withValues(alpha: 0.9),
                  ),
                ),
              ),
              Text(
                'VAL $validade',
                style: theme.getTextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: corTexto.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
