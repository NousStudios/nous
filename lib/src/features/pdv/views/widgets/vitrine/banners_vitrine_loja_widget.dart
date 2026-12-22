import 'package:flutter/material.dart';
import 'package:nous/src/core/theme/theme_controller.dart';
import 'package:nous/src/features/pdv/models/banner_loja.dart';

/// Exibe os banners ativos da loja logo acima das categorias/destaques na Vitrine.
class BannersVitrineLojaWidget extends StatelessWidget {
  final AppTheme theme;
  final List<BannerLoja> banners;

  const BannersVitrineLojaWidget({
    super.key,
    required this.theme,
    required this.banners,
  });

  @override
  Widget build(BuildContext context) {
    final ativos = banners.where((b) => b.ativo && !b.excluido && b.temConteudo).toList();
    if (ativos.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: ativos
            .map(
              (b) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: theme.borderColor.withValues(alpha: 0.9),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (b.titulo.trim().isNotEmpty)
                      Row(
                        children: [
                          Icon(
                            Icons.campaign_outlined,
                            size: 16,
                            color: theme.textColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              b.titulo,
                              style: theme.getTextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: theme.textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    if (b.titulo.trim().isNotEmpty &&
                        b.texto.trim().isNotEmpty)
                      const SizedBox(height: 6),
                    if (b.texto.trim().isNotEmpty)
                      Text(
                        b.texto,
                        style: theme.getTextStyle(
                          fontSize: 12.5,
                          color: theme.secondaryTextColor,
                        ),
                      ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}
