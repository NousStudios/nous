import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/data/gestao_financeira_nous_dados.dart';
import 'package:url_launcher/url_launcher.dart';

/// Seção "Como apoiar agora" espelhando a seção 2 de `www.nousstudios.com.br/apoio.html`.
class SecaoApoioNousWidget extends StatelessWidget {
  final AppTheme theme;

  const SecaoApoioNousWidget({
    super.key,
    required this.theme,
  });

  Future<void> _abrirUrl(BuildContext context, String url) async {
    final uri = Uri.parse(url);
    final abriu = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!abriu && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Não foi possível abrir: $url')),
      );
    }
  }

  void _copiarPix(BuildContext context) {
    Clipboard.setData(
      const ClipboardData(text: GestaoFinanceiraNousDados.chavePixOficial),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Chave Pix copiada para a área de transferência!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'CONTRIBUIR',
          style: theme.getTextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: theme.secondaryTextColor,
          ).copyWith(letterSpacing: 1.4),
        ),
        const SizedBox(height: 4),
        Text(
          'Como apoiar agora',
          style: theme.getTextStyle(
            fontSize: 22,
            fontWeight: FontWeight.normal,
            color: theme.textColor,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Você pode ajudar com qualquer valor via Pix, apoiar todo mês pelo '
          'APOIA.se ou combinar a doação direta de peças escrevendo por e-mail.',
          style: theme.getTextStyle(
            fontSize: 13.5,
            color: theme.secondaryTextColor,
          ).copyWith(height: 1.5),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: theme.borderColor.withValues(alpha: 0.6)),
              bottom: BorderSide(color: theme.borderColor.withValues(alpha: 0.6)),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final infoPix = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chave Pix (E-mail) • ${GestaoFinanceiraNousDados.titularPix}',
                    style: theme.getTextStyle(
                      fontSize: 12,
                      color: theme.secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    GestaoFinanceiraNousDados.chavePixOficial,
                    style: theme.getTextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: theme.textColor,
                    ),
                  ),
                ],
              );

              final botaoCopiar = ElevatedButton.icon(
                onPressed: () => _copiarPix(context),
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: Text(
                  'Copiar chave Pix',
                  style: theme.getTextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: theme.buttonTextColor,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.buttonColor,
                  foregroundColor: theme.buttonTextColor,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              );

              if (constraints.maxWidth < 460) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    infoPix,
                    const SizedBox(height: 12),
                    botaoCopiar,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(child: infoPix),
                  const SizedBox(width: 12),
                  botaoCopiar,
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 10,
          children: [
            OutlinedButton.icon(
              onPressed: () =>
                  _abrirUrl(context, GestaoFinanceiraNousDados.urlApoiaSe),
              icon: Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: theme.textColor,
              ),
              label: Text(
                'Apoiar no APOIA.se',
                style: theme.getTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.textColor,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.textColor,
                side: BorderSide(color: theme.borderColor),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () =>
                  _abrirUrl(context, GestaoFinanceiraNousDados.emailDoacao),
              icon: Icon(
                Icons.mail_outline_rounded,
                size: 16,
                color: theme.textColor,
              ),
              label: Text(
                'Doar componente por e-mail',
                style: theme.getTextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: theme.textColor,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor: theme.textColor,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
