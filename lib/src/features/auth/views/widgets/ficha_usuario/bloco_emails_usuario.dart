import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/core/widgets/texto_rolante.dart';
import 'package:nous/src/features/auth/models/usuario_nous.dart';

/// Bloco que exibe e gerencia os e-mails associados ao CPF do usuário.
class BlocoEmailsUsuario extends StatelessWidget {
  final AppTheme theme;
  final UsuarioNous usuario;
  final String? emailAtivo;
  final bool ehProprioUsuario;
  final bool ocultarDados;
  final BoxDecoration decoracao;
  final VoidCallback? onAdicionarEmail;
  final ValueChanged<String>? onRemoverEmail;

  const BlocoEmailsUsuario({
    super.key,
    required this.theme,
    required this.usuario,
    required this.emailAtivo,
    this.ehProprioUsuario = false,
    required this.ocultarDados,
    required this.decoracao,
    this.onAdicionarEmail,
    this.onRemoverEmail,
  });

  @override
  Widget build(BuildContext context) {
    final podeRemover = usuario.emails.length > 1;
    final conteudo = Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: decoracao,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              'E-mails Associados ao CPF',
              textAlign: TextAlign.center,
              style: theme.getTextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: theme.textColor,
              ),
            ),
          ),
          if (usuario.emails.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                'Nenhum e-mail cadastrado.',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 12,
                  color: theme.secondaryTextColor,
                ),
              ),
            )
          else
            for (final email in usuario.emails)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 3,
                ),
                child: Row(
                  children: [
                    Icon(
                      (emailAtivo?.trim().toLowerCase() ==
                              email.trim().toLowerCase())
                          ? Icons.check_circle_outline
                          : Icons.mail_outline,
                      size: 16,
                      color: (emailAtivo?.trim().toLowerCase() ==
                              email.trim().toLowerCase())
                          ? theme.textColor
                          : theme.secondaryTextColor,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextoRolante(
                            texto: email,
                            style: theme.getTextStyle(
                              fontSize: 12,
                              color: (emailAtivo?.trim().toLowerCase() ==
                                      email.trim().toLowerCase())
                                  ? theme.textColor
                                  : theme.secondaryTextColor,
                              fontWeight: (emailAtivo?.trim().toLowerCase() ==
                                      email.trim().toLowerCase())
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                            ),
                          ),
                          if (!usuario.emailEstaVerificado(email))
                            Text(
                              'Pendente de verificação Google',
                              style: theme.getTextStyle(
                                fontSize: 10,
                                color: theme.secondaryTextColor,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (emailAtivo?.trim().toLowerCase() ==
                        email.trim().toLowerCase()) ...[
                      Text(
                        'Ativo',
                        style: theme.getTextStyle(
                          fontSize: 10,
                          color: theme.textColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    if (ehProprioUsuario && onRemoverEmail != null)
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        tooltip: podeRemover
                            ? 'Desassociar e-mail'
                            : 'Mínimo de 1 e-mail obrigatório',
                        icon: Icon(
                          Icons.delete_outline,
                          size: 17,
                          color: podeRemover
                              ? theme.dangerColor
                              : theme.secondaryTextColor.withValues(alpha: 0.4),
                        ),
                        onPressed: podeRemover
                            ? () => onRemoverEmail!(email)
                            : null,
                      ),
                  ],
                ),
              ),
          if (ehProprioUsuario && !podeRemover && usuario.emails.length == 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
              child: Text(
                'O único e-mail associado ao CPF não pode ser removido.',
                textAlign: TextAlign.center,
                style: theme.getTextStyle(
                  fontSize: 10.5,
                  color: theme.secondaryTextColor,
                ),
              ),
            ),
          if (ehProprioUsuario && onAdicionarEmail != null) ...[
            const SizedBox(height: 10),
            Center(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.textColor,
                  side: BorderSide(color: theme.borderColor),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: onAdicionarEmail,
                icon: Icon(Icons.add, size: 16, color: theme.textColor),
                label: Text(
                  'Adicionar e-mail',
                  style: theme.getTextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.textColor,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (!ocultarDados) return conteudo;

    return IgnorePointer(
      ignoring: true,
      child: ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: 5.5, sigmaY: 5.5),
        child: conteudo,
      ),
    );
  }
}
