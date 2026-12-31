import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/themed_text_field.dart';
import 'package:nous/src/features/pdv/services/telefone_input_formatter.dart';

/// Lista editável de telefones adicionais na ficha do cliente.
class ListaTelefonesAdicionaisWidget extends StatelessWidget {
  final AppTheme theme;
  final List<TextEditingController> controllers;
  final VoidCallback onAdicionar;
  final ValueChanged<int> onRemover;

  const ListaTelefonesAdicionaisWidget({
    super.key,
    required this.theme,
    required this.controllers,
    required this.onAdicionar,
    required this.onRemover,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < controllers.length; i++) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ThemedTextField(
                  theme: theme,
                  controller: controllers[i],
                  label: 'Telefone adicional ${i + 1}',
                  tipoDeTeclado: TextInputType.phone,
                  formatadores: [TelefoneInputFormatter()],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Remover telefone',
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: theme.dangerColor,
                ),
                onPressed: () => onRemover(i),
              ),
            ],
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onAdicionar,
            icon: const Icon(Icons.add_call, size: 15),
            label: Text(
              'Adicionar telefone',
              style: theme.getTextStyle(
                fontSize: 11.5,
                color: theme.textColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Lista editável de e-mails adicionais na ficha do cliente.
class ListaEmailsAdicionaisWidget extends StatelessWidget {
  final AppTheme theme;
  final List<TextEditingController> controllers;
  final VoidCallback onAdicionar;
  final ValueChanged<int> onRemover;

  const ListaEmailsAdicionaisWidget({
    super.key,
    required this.theme,
    required this.controllers,
    required this.onAdicionar,
    required this.onRemover,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < controllers.length; i++) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: ThemedTextField(
                  theme: theme,
                  controller: controllers[i],
                  label: 'Email adicional ${i + 1}',
                  tipoDeTeclado: TextInputType.emailAddress,
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: 'Remover email',
                icon: Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: theme.dangerColor,
                ),
                onPressed: () => onRemover(i),
              ),
            ],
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
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: onAdicionar,
            icon: const Icon(Icons.alternate_email, size: 15),
            label: Text(
              'Adicionar email',
              style: theme.getTextStyle(
                fontSize: 11.5,
                color: theme.textColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
